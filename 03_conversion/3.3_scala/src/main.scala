import java.io.{File, PrintWriter}
import scala.collection.mutable.{ArrayBuffer, LinkedHashMap, ListBuffer}
import scala.io.Source

case class BibEntry(entryType: String, citeKey: String, fields: Map[String, String])

class BibParser(private val src: String) {
  private var pos: Int = 0
  private val len: Int = src.length

  private def skipWhitespace(): Unit = {
    while (pos < len && src.charAt(pos).isWhitespace) pos += 1
  }

  private def readIdentifier(): String = {
    val start = pos
    while (pos < len && (src.charAt(pos).isLetterOrDigit || src.charAt(pos) == '_' || src.charAt(pos) == '-')) {
      pos += 1
    }
    src.substring(start, pos)
  }

  private def readBracedValue(): String = {
    // Предполагается, что src.charAt(pos) == '{'
    pos += 1
    val sb = new StringBuilder
    var depth = 1
    while (pos < len && depth > 0) {
      val ch = src.charAt(pos)
      if (ch == '{') {
        depth += 1
        sb.append(ch)
      } else if (ch == '}') {
        depth -= 1
        if (depth > 0) sb.append(ch)
      } else {
        sb.append(ch)
      }
      pos += 1
    }
    sb.toString().trim
  }

  private def readQuotedValue(): String = {
    // Предполагается, что src.charAt(pos) == '"'
    pos += 1
    val sb = new StringBuilder
    var braceDepth = 0
    var closed = false
    while (pos < len && !closed) {
      val ch = src.charAt(pos)
      if (ch == '\\' && pos + 1 < len) {
        sb.append(src.charAt(pos + 1))
        pos += 2
      } else if (ch == '{') {
        braceDepth += 1
        sb.append(ch)
        pos += 1
      } else if (ch == '}') {
        if (braceDepth > 0) braceDepth -= 1
        sb.append(ch)
        pos += 1
      } else if (ch == '"' && braceDepth == 0) {
        closed = true
        pos += 1
      } else {
        sb.append(ch)
        pos += 1
      }
    }
    sb.toString().trim
  }

  private def readBareValue(): String = {
    val start = pos
    while (pos < len && src.charAt(pos) != ',' && src.charAt(pos) != '}' && !src.charAt(pos).isWhitespace) {
      pos += 1
    }
    src.substring(start, pos).trim
  }

  private def readValue(): String = {
    skipWhitespace()
    if (pos >= len) ""
    else src.charAt(pos) match {
      case '{' => readBracedValue()
      case '"' => readQuotedValue()
      case _   => readBareValue()
    }
  }

  def parseAll(): List[BibEntry] = {
    val entries = ListBuffer[BibEntry]()
    while (pos < len) {
      val atIdx = src.indexOf('@', pos)
      if (atIdx < 0) {
        pos = len
      } else {
        pos = atIdx + 1
        val entryType = readIdentifier().toLowerCase
        skipWhitespace()
        if (pos < len && src.charAt(pos) == '{') {
          pos += 1
          skipWhitespace()

          val keyStart = pos
          while (pos < len && src.charAt(pos) != ',' && src.charAt(pos) != '}') pos += 1
          val citeKey = src.substring(keyStart, pos).trim
          if (pos < len && src.charAt(pos) == ',') pos += 1

          val fields = LinkedHashMap[String, String]()
          var done = false
          while (pos < len && !done) {
            skipWhitespace()
            if (pos >= len || src.charAt(pos) == '}') {
              if (pos < len) pos += 1
              done = true
            } else if (src.charAt(pos) == ',') {
              pos += 1
            } else {
              val fieldName = readIdentifier().toLowerCase
              skipWhitespace()
              if (pos < len && src.charAt(pos) == '=') {
                pos += 1
                val value = readValue()
                if (fieldName.nonEmpty) fields(fieldName) = value
              } else {
                // Пропуск некорректного токена до запятой или закрывающей скобки
                while (pos < len && src.charAt(pos) != ',' && src.charAt(pos) != '}') pos += 1
              }
            }
          }

          if (entryType.nonEmpty && entryType != "comment" && entryType != "preamble") {
            entries += BibEntry(entryType, citeKey, fields.toMap)
          }
        }
      }
    }
    entries.toList
  }
}

object Main {
  private def stripBraces(s: String): String =
    s.replace("{", "").replace("}", "").replaceAll("\\s+", " ").trim

  // Разбиение списка авторов по слову "and" только на верхнем уровне вложенности скобок
  private def splitAuthors(raw: String): List[String] = {
    val authors = ArrayBuffer[String]()
    val current = new StringBuilder
    var depth = 0
    var i = 0
    val n = raw.length

    while (i < n) {
      val ch = raw.charAt(i)
      if (ch == '{') {
        depth += 1
        current.append(ch)
        i += 1
      } else if (ch == '}') {
        if (depth > 0) depth -= 1
        current.append(ch)
        i += 1
      } else if (depth == 0 && i + 5 <= n &&
        raw.charAt(i).isWhitespace &&
        raw.substring(i + 1, i + 4).equalsIgnoreCase("and") &&
        raw.charAt(i + 4).isWhitespace) {
        val cleaned = stripBraces(current.toString())
        if (cleaned.nonEmpty) authors += cleaned
        current.clear()
        i += 5
      } else {
        current.append(ch)
        i += 1
      }
    }

    val last = stripBraces(current.toString())
    if (last.nonEmpty) authors += last
    authors.toList
  }

  private def splitPages(raw: String): (Option[String], Option[String]) = {
    val cleaned = stripBraces(raw)
    val parts = cleaned.split("\\s*(?:--|-|–)\\s*").map(_.trim).filter(_.nonEmpty)
    parts.length match {
      case 0 => (None, None)
      case 1 => (Some(parts(0)), None)
      case _ => (Some(parts(0)), Some(parts(1)))
    }
  }

  private def mapType(entryType: String): String = entryType match {
    case "article"       => "JOUR"
    case "book"          => "BOOK"
    case "inproceedings" => "CONF"
    case _               => "GEN"
  }

  private def toRis(entry: BibEntry): String = {
    val lines = ListBuffer[String]()
    lines += s"TY  - ${mapType(entry.entryType)}"
    if (entry.citeKey.nonEmpty) lines += s"ID  - ${entry.citeKey}"

    entry.fields.get("author").foreach { rawAuthors =>
      splitAuthors(rawAuthors).foreach(a => lines += s"AU  - $a")
    }
    entry.fields.get("title").foreach(t => lines += s"TI  - ${stripBraces(t)}")
    entry.fields.get("year").foreach(y => lines += s"PY  - ${stripBraces(y)}")

    val venue = entry.fields.get("journal").orElse(entry.fields.get("booktitle"))
    venue.foreach(v => lines += s"JO  - ${stripBraces(v)}")

    entry.fields.get("volume").foreach(v => lines += s"VL  - ${stripBraces(v)}")
    entry.fields.get("publisher").foreach(p => lines += s"PB  - ${stripBraces(p)}")

    entry.fields.get("pages").foreach { rawPages =>
      val (sp, ep) = splitPages(rawPages)
      sp.foreach(p => lines += s"SP  - $p")
      ep.foreach(p => lines += s"EP  - $p")
    }

    lines += "ER  - "
    lines.mkString("\n")
  }

  def main(args: Array[String]): Unit = {
    val inputPath  = if (args.length >= 1) args(0) else "examples/refs.bib"
    val outputPath = if (args.length >= 2) args(1) else "examples/refs.ris"

    val inFile = new File(inputPath)
    if (!inFile.exists()) {
      System.err.println(s"Ошибка: входной файл '$inputPath' не найден.")
      sys.exit(1)
    }

    val source = Source.fromFile(inFile, "UTF-8")
    val content = try source.mkString finally source.close()

    val entries = new BibParser(content).parseAll()
    if (entries.isEmpty) {
      System.err.println(s"Ошибка: в файле '$inputPath' не найдено записей BibTeX.")
      sys.exit(1)
    }

    val risText = entries.map(toRis).mkString("\n\n") + "\n"
    val writer = new PrintWriter(outputPath, "UTF-8")
    try writer.write(risText) finally writer.close()

    println(s"Конвертировано записей: ${entries.size}")
    println(s"Результат сохранён в: $outputPath\n")
    println(risText)
  }
}