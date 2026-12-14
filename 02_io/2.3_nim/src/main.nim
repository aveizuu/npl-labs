import std/[os, strutils, tables, strformat]
from std/unicode import runeLen

type
  KeyInfo = object
    hand: char    # 'L' или 'R'
    finger: int   # 1..5
    row: string   # "top", "home", "bottom"

  LayoutMap = Table[char, KeyInfo]

  LayoutStats = object
    name: string
    totalKeys: int
    bigrams: int
    alternations: int
    sameFingerBigrams: int
    fingerCounts: Table[string, int]
    rowCounts: Table[string, int]

const
  FingerOrder = [
    ("L1", "Л-мизинец"),
    ("L2", "Л-безымянный"),
    ("L3", "Л-средний"),
    ("L4", "Л-указательный"),
    ("L5", "Л-большой"),
    ("R5", "П-большой"),
    ("R4", "П-указательный"),
    ("R3", "П-средний"),
    ("R2", "П-безымянный"),
    ("R1", "П-мизинец")
  ]

proc padRight(s: string, width: int): string =
  let diff = width - runeLen(s)
  if diff > 0: s & repeat(' ', diff) else: s

proc padLeft(s: string, width: int): string =
  let diff = width - runeLen(s)
  if diff > 0: repeat(' ', diff) & s else: s

proc loadLayouts(path: string): Table[string, LayoutMap] =
  result = initTable[string, LayoutMap]()
  if not fileExists(path):
    stderr.writeLine("Ошибка: файл раскладок не найден: " & path)
    quit(1)

  var currentLayout = ""
  var lineNo = 0
  for rawLine in lines(path):
    inc lineNo
    let line = rawLine.strip()
    if line.len == 0 or line.startsWith("#"):
      continue
    if line.startsWith("[") and line.endsWith("]"):
      currentLayout = line[1 .. ^2].strip().toUpperAscii()
      if currentLayout notin result:
        result[currentLayout] = initTable[char, KeyInfo]()
      continue

    if currentLayout.len == 0:
      stderr.writeLine(&"Ошибка: строка {lineNo} вне секции раскладки")
      quit(1)

    let parts = line.splitWhitespace()
    if parts.len != 4:
      stderr.writeLine(&"Предупреждение: строка {lineNo} пропущена (неверный формат)")
      continue

    let keyToken = parts[0]
    let ch = if keyToken.toUpperAscii() == "SPACE": ' ' else: keyToken[0].toLowerAscii()
    let hand = parts[1].toUpperAscii()[0]
    let finger = parseInt(parts[2])
    let row = parts[3].toLowerAscii()

    if hand notin {'L', 'R'} or finger < 1 or finger > 5:
      stderr.writeLine(&"Предупреждение: строка {lineNo} — некорректная рука или палец")
      continue

    result[currentLayout][ch] = KeyInfo(hand: hand, finger: finger, row: row)

proc analyzeFile(textPath: string, name: string, layout: LayoutMap): LayoutStats =
  result.name = name
  result.fingerCounts = initTable[string, int]()
  result.rowCounts = initTable[string, int]()
  for (code, _) in FingerOrder:
    result.fingerCounts[code] = 0
  result.rowCounts["top"] = 0
  result.rowCounts["home"] = 0
  result.rowCounts["bottom"] = 0

  var f: File
  if not open(f, textPath, fmRead):
    stderr.writeLine("Ошибка открытия текстового файла: " & textPath)
    quit(1)
  defer: f.close()

  var hasPrev = false
  var prevCh: char = '\0'
  var prevInfo: KeyInfo

  var buf: array[4096, char]
  while true:
    let nRead = f.readChars(buf)
    if nRead == 0:
      break
    for i in 0 ..< nRead:
      let ch = buf[i].toLowerAscii()
      if ch in layout:
        let info = layout[ch]
        inc result.totalKeys
        let fCode = $info.hand & $info.finger
        result.fingerCounts[fCode] = result.fingerCounts.getOrDefault(fCode) + 1
        result.rowCounts[info.row] = result.rowCounts.getOrDefault(info.row) + 1

        if hasPrev:
          inc result.bigrams
          if info.hand != prevInfo.hand:
            inc result.alternations
          elif info.finger == prevInfo.finger and ch != prevCh:
            inc result.sameFingerBigrams

        hasPrev = true
        prevCh = ch
        prevInfo = info
      else:
        hasPrev = false

proc pct(part, total: int): float =
  if total == 0: 0.0 else: (part.float / total.float) * 100.0

proc makeBar(percent: float, maxPercent: float, width = 20): string =
  if maxPercent <= 0.0: return ""
  let barLen = int((percent / maxPercent) * width.float + 0.5)
  result = repeat('#', barLen)

proc buildReport(q, d: LayoutStats, textPath: string): string =
  var lines: seq[string] = @[]
  lines.add("=== Анализ эргономики раскладок (QWERTY vs DVORAK) ===")
  lines.add("Файл: " & textPath)
  lines.add(&"Учтено нажатий: QWERTY = {q.totalKeys}, DVORAK = {d.totalKeys}")
  lines.add("")

  let qAlt    = pct(q.alternations, q.bigrams)
  let dAlt    = pct(d.alternations, d.bigrams)
  let qSfb    = pct(q.sameFingerBigrams, q.bigrams)
  let dSfb    = pct(d.sameFingerBigrams, d.bigrams)
  let qHome   = pct(q.rowCounts["home"], q.totalKeys)
  let dHome   = pct(d.rowCounts["home"], d.totalKeys)
  let qTop    = pct(q.rowCounts["top"], q.totalKeys)
  let dTop    = pct(d.rowCounts["top"], d.totalKeys)
  let qBottom = pct(q.rowCounts["bottom"], q.totalKeys)
  let dBottom = pct(d.rowCounts["bottom"], d.totalKeys)

  lines.add(padRight("Метрика", 34) & " | " & padLeft("QWERTY", 12) & " | " & padLeft("DVORAK", 12))
  lines.add(repeat('-', 65))
  lines.add(padRight("Чередование рук (%)", 34) & fmt" | {qAlt:>11.2f}% | {dAlt:>11.2f}%")
  lines.add(padRight("Прыжки одним пальцем (SFB, шт.)", 34) & fmt" | {q.sameFingerBigrams:>12} | {d.sameFingerBigrams:>12}")
  lines.add(padRight("Доля SFB (%)", 34) & fmt" | {qSfb:>11.2f}% | {dSfb:>11.2f}%")
  lines.add(padRight("Домашний ряд (%)", 34) & fmt" | {qHome:>11.2f}% | {dHome:>11.2f}%")
  lines.add(padRight("Верхний ряд (%)", 34) & fmt" | {qTop:>11.2f}% | {dTop:>11.2f}%")
  lines.add(padRight("Нижний ряд (%)", 34) & fmt" | {qBottom:>11.2f}% | {dBottom:>11.2f}%")
  lines.add("")
  lines.add("=== ASCII-карта нагрузки по пальцам ===")

  var maxPct = 0.0
  for (code, _) in FingerOrder:
    maxPct = max(maxPct, max(pct(q.fingerCounts[code], q.totalKeys), pct(d.fingerCounts[code], d.totalKeys)))

  for (code, label) in FingerOrder:
    let qp = pct(q.fingerCounts[code], q.totalKeys)
    let dp = pct(d.fingerCounts[code], d.totalKeys)
    if qp == 0.0 and dp == 0.0:
      continue
    lines.add(&"{code} ({label}):")
    lines.add(fmt"   QWERTY {qp:>5.1f}% | {makeBar(qp, maxPct)}")
    lines.add(fmt"   DVORAK {dp:>5.1f}% | {makeBar(dp, maxPct)}")

  lines.add("")
  var qWins = 0
  var dWins = 0
  if qAlt > dAlt: inc qWins else: inc dWins
  if qSfb < dSfb: inc qWins else: inc dWins
  if qHome > dHome: inc qWins else: inc dWins

  let verdict =
    if dWins > qWins: "DVORAK показывает меньшую нагрузку и более высокую эргономичность на данном тексте."
    elif qWins > dWins: "QWERTY показывает лучшую эргономичность на данном тексте."
    else: "Раскладки показали сопоставимые результаты на данном тексте."
  lines.add("Итог: " & verdict)

  result = lines.join("\n") & "\n"

proc main() =
  let textPath    = if paramCount() >= 1: paramStr(1) else: "examples/sample.txt"
  let layoutsPath = if paramCount() >= 2: paramStr(2) else: "examples/layouts.txt"
  let reportPath  = if paramCount() >= 3: paramStr(3) else: "examples/ergonomics_report.txt"

  let layouts = loadLayouts(layoutsPath)
  if "QWERTY" notin layouts or "DVORAK" notin layouts:
    stderr.writeLine("Ошибка: в файле раскладок должны присутствовать секции [QWERTY] и [DVORAK].")
    quit(1)

  let qStats = analyzeFile(textPath, "QWERTY", layouts["QWERTY"])
  let dStats = analyzeFile(textPath, "DVORAK", layouts["DVORAK"])

  let report = buildReport(qStats, dStats, textPath)
  echo report

  writeFile(reportPath, report)
  echo "Статистика сохранена в: " & reportPath

main()