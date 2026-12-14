import java.io.File
import kotlin.math.abs

data class Expense(
    val payer: String,
    val amountKopecks: Long,
    val participants: List<String>,
    val comment: String
)

data class Transfer(
    val from: String,
    val to: String,
    val amountKopecks: Long
)

fun parseKopecks(raw: String): Long? {
    val cleaned = raw.trim().replace(',', '.')
    val match = Regex("""^(\d+)(?:\.(\d{1,2}))?$""").matchEntire(cleaned) ?: return null
    val rubles = match.groupValues[1].toLongOrNull() ?: return null
    val fracRaw = match.groupValues[2]
    val kopecks = when (fracRaw.length) {
        0 -> 0L
        1 -> (fracRaw + "0").toLong()
        2 -> fracRaw.toLong()
        else -> return null
    }
    val total = rubles * 100L + kopecks
    return if (total > 0L) total else null
}

fun formatKopecks(amount: Long): String {
    val sign = if (amount < 0) "-" else ""
    val a = abs(amount)
    return "%s%d.%02d руб.".format(sign, a / 100L, a % 100L)
}

fun formatPlainAmount(amount: Long): String {
    val a = abs(amount)
    return "%d.%02d".format(a / 100L, a % 100L)
}

fun loadExpenses(file: File): MutableList<Expense> {
    val list = mutableListOf<Expense>()
    if (!file.exists()) return list

    file.readLines(Charsets.UTF_8).forEachIndexed { idx, raw ->
        val line = raw.trim()
        if (line.isEmpty() || line.startsWith("#")) return@forEachIndexed

        val parts = line.split(";")
        if (parts.size < 3) {
            System.err.println("Предупреждение (строка ${idx + 1}): недостаточно полей — '$line'")
            return@forEachIndexed
        }

        val payer = parts[0].trim()
        val amount = parseKopecks(parts[1])
        val participants = parts[2].split(",").map { it.trim() }.filter { it.isNotEmpty() }.distinct()
        val comment = if (parts.size >= 4) parts.drop(3).joinToString(";").trim() else ""

        if (payer.isEmpty() || amount == null || participants.isEmpty()) {
            System.err.println("Предупреждение (строка ${idx + 1}): некорректные данные — '$line'")
            return@forEachIndexed
        }

        list.add(Expense(payer, amount, participants, comment))
    }
    return list
}

fun computeBalances(expenses: List<Expense>): Map<String, Long> {
    val balances = linkedMapOf<String, Long>()
    for (e in expenses) {
        balances[e.payer] = (balances[e.payer] ?: 0L) + e.amountKopecks

        val count = e.participants.size.toLong()
        val baseShare = e.amountKopecks / count
        var remainder = (e.amountKopecks % count).toInt()

        // Распределяем неделимый остаток по 1 копейке, чтобы сумма балансов была строго 0
        for (p in e.participants) {
            val extra = if (remainder > 0) {
                remainder--
                1L
            } else {
                0L
            }
            balances[p] = (balances[p] ?: 0L) - (baseShare + extra)
        }
    }
    return balances
}

// Жадный алгоритм: на каждом шаге сводим максимального должника с максимальным кредитором.
// Не гарантирует глобальный минимум в общем случае (NP-полная задача), но гарантирует <= k - 1 переводов.
fun settleDebtsGreedy(balances: Map<String, Long>): List<Transfer> {
    val debtors = balances.filter { it.value < 0L }
        .map { it.key to -it.value }
        .toMutableList()
    val creditors = balances.filter { it.value > 0L }
        .map { it.key to it.value }
        .toMutableList()

    val transfers = mutableListOf<Transfer>()

    while (debtors.isNotEmpty() && creditors.isNotEmpty()) {
        debtors.sortWith(compareByDescending<Pair<String, Long>> { it.second }.thenBy { it.first })
        creditors.sortWith(compareByDescending<Pair<String, Long>> { it.second }.thenBy { it.first })

        val (debtorName, debtAmt) = debtors.removeAt(0)
        val (creditorName, credAmt) = creditors.removeAt(0)

        val transferAmt = minOf(debtAmt, credAmt)
        transfers.add(Transfer(debtorName, creditorName, transferAmt))

        if (debtAmt > transferAmt) {
            debtors.add(debtorName to (debtAmt - transferAmt))
        }
        if (credAmt > transferAmt) {
            creditors.add(creditorName to (credAmt - transferAmt))
        }
    }
    return transfers
}

fun buildReport(expenses: List<Expense>, balances: Map<String, Long>, transfers: List<Transfer>): String {
    val sb = StringBuilder()
    val nonZeroCount = balances.values.count { it != 0L }

    sb.appendLine("=== Отчёт по взаиморасчётам группы ===")
    sb.appendLine("Учтено трат: ${expenses.size} | Общая сумма: ${formatKopecks(expenses.sumOf { it.amountKopecks })}")
    sb.appendLine()
    sb.appendLine("Чистые балансы участников (+ переплата, - долг):")
    for ((name, bal) in balances.entries.sortedByDescending { it.value }) {
        val prefix = if (bal > 0) "+" else ""
        sb.appendLine("  %-15s : %s%s".format(name, prefix, formatKopecks(bal)))
    }

    sb.appendLine()
    sb.appendLine("Рекомендуемые переводы (${transfers.size} шт.):")
    if (transfers.isEmpty()) {
        sb.appendLine("  Переводы не требуются — все расчёты сведены.")
    } else {
        transfers.forEachIndexed { i, t ->
            sb.appendLine("  ${i + 1}. ${t.from} -> ${t.to}: ${formatKopecks(t.amountKopecks)}")
        }
    }

    sb.appendLine()
    sb.appendLine("Примечание об алгоритме:")
    sb.appendLine("  Использован жадный алгоритм (максимальный должник <-> максимальный кредитор).")
    sb.appendLine("  Он не гарантирует абсолютный минимум числа переводов в общем случае (NP-полная задача),")
    val upperBound = if (nonZeroCount > 0) nonZeroCount - 1 else 0
    sb.appendLine("  но гарантирует не более k - 1 = $upperBound переводов для k = $nonZeroCount участников с ненулевым балансом.")
    return sb.toString()
}

fun main(args: Array<String>) {
    val expensesFile = File(args.getOrNull(0) ?: "examples/expenses.txt")
    val reportFile = File(args.getOrNull(1) ?: "examples/settlement_report.txt")

    val expenses = loadExpenses(expensesFile)
    println("Утилита взаиморасчётов группы")
    println("Файл трат: ${expensesFile.path} (загружено записей: ${expenses.size})")

    while (true) {
        println("\nМеню:")
        println("  1) Показать список трат")
        println("  2) Добавить новую трату (с записью в файл)")
        println("  3) Рассчитать балансы и переводы (+ сохранить отчёт)")
        println("  0) Выход")
        print("Выбор: ")

        val cmd = readLine()?.trim() ?: break
        when (cmd) {
            "0" -> {
                println("Завершение работы.")
                break
            }
            "1" -> {
                if (expenses.isEmpty()) {
                    println("Список трат пуст.")
                } else {
                    println("\nТекущие траты:")
                    expenses.forEachIndexed { i, e ->
                        println("  ${i + 1}. ${e.payer} оплатил(а) ${formatKopecks(e.amountKopecks)} за [${e.participants.joinToString(", ")}] — ${e.comment}")
                    }
                }
            }
            "2" -> {
                print("Кто оплатил: ")
                val payer = readLine()?.trim().orEmpty()
                print("Сумма (например, 850.50): ")
                val amount = parseKopecks(readLine().orEmpty())
                print("За кого делится сумма (имена через запятую): ")
                val participants = readLine().orEmpty()
                    .split(",").map { it.trim() }.filter { it.isNotEmpty() }.distinct()
                print("Комментарий: ")
                val comment = readLine()?.trim().orEmpty().replace(";", ",")

                if (payer.isEmpty() || amount == null || participants.isEmpty()) {
                    println("Ошибка: проверьте имя плательщика, положительную сумму и список участников.")
                } else {
                    val exp = Expense(payer, amount, participants, comment)
                    expenses.add(exp)
                    val line = "${exp.payer};${formatPlainAmount(exp.amountKopecks)};${exp.participants.joinToString(",")};${exp.comment}\n"
                    if (!expensesFile.exists()) {
                        expensesFile.parentFile?.mkdirs()
                        expensesFile.writeText("# Формат: Плательщик;Сумма;Участник1,Участник2,...;Комментарий\n", Charsets.UTF_8)
                    }
                    expensesFile.appendText(line, Charsets.UTF_8)
                    println("Трата добавлена и сохранена в ${expensesFile.path}.")
                }
            }
            "3" -> {
                if (expenses.isEmpty()) {
                    println("Нет трат для расчёта.")
                } else {
                    val balances = computeBalances(expenses)
                    val transfers = settleDebtsGreedy(balances)
                    val report = buildReport(expenses, balances, transfers)
                    println("\n$report")
                    reportFile.parentFile?.mkdirs()
                    reportFile.writeText(report, Charsets.UTF_8)
                    println("Отчёт сохранён в: ${reportFile.path}")
                }
            }
            else -> println("Неизвестная команда, выберите 0–3.")
        }
    }
}