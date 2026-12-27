import SwiftUI

/// High-contrast dark-editor (`#141923`) linear-scan syntax highlighter supporting
/// JSON, Python, SQL, YAML, HTTP, and Bash with zero regex overhead and full UTF-8 safety.
public enum SyntaxHighlightFormatter: Sendable {
    private static let baseColor = Color(red: 0.902, green: 0.929, blue: 0.969)    // #E6EDF7
    private static let commentColor = Color(red: 0.494, green: 0.549, blue: 0.627) // #7E8CA0
    private static let stringColor = Color(red: 0.647, green: 0.910, blue: 0.529)  // #A5E887
    private static let keyColor = Color(red: 0.490, green: 0.827, blue: 0.988)     // #7DD3FC
    private static let numberColor = Color(red: 0.992, green: 0.729, blue: 0.455)  // #FDBA74
    private static let keywordColor = Color(red: 0.957, green: 0.447, blue: 0.714) // #F472B6

    private enum Language {
        case json, python, sql, yaml, http, bash
        init(raw: String) {
            switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "python", "py": self = .python
            case "sql", "duckdb", "sqlite": self = .sql
            case "yaml", "yml": self = .yaml
            case "http", "rest": self = .http
            case "bash", "sh", "shell", "zsh": self = .bash
            default: self = .json
            }
        }
    }

    private static let boolNulls: Set<String> = ["true", "false", "null", "True", "False", "None"]
    private static let pyKeywords: Set<String> = [
        "def", "class", "return", "if", "elif", "else", "for", "while", "in", "not", "and",
        "or", "try", "except", "finally", "with", "as", "import", "from", "async", "await",
        "break", "continue", "pass", "raise", "yield", "lambda", "assert", "is"
    ]
    private static let sqlKeywords: Set<String> = [
        "SELECT", "FROM", "WHERE", "GROUP", "BY", "ORDER", "HAVING", "JOIN", "LEFT", "RIGHT",
        "INNER", "OUTER", "ON", "AS", "AND", "OR", "NOT", "IN", "IS", "NULL", "LIMIT", "OFFSET",
        "WITH", "CREATE", "TABLE", "INSERT", "INTO", "VALUES", "UPDATE", "SET", "DELETE",
        "CASE", "WHEN", "THEN", "ELSE", "END", "DISTINCT", "UNION", "ASC", "DESC",
        "ABS", "SUM", "COUNT", "AVG", "MIN", "MAX", "COALESCE", "CAST"
    ]
    private static let bashKeywords: Set<String> = [
        "if", "then", "else", "elif", "fi", "for", "do", "done", "case", "esac", "export",
        "local", "return", "curl", "git", "python", "python3", "pytest", "docker", "npx", "uv", "echo"
    ]
    private static let httpVerbs: Set<String> = ["GET", "POST", "PUT", "PATCH", "DELETE", "HEAD", "OPTIONS"]

    public static func highlight(_ code: String, language: String) -> AttributedString {
        guard !code.isEmpty else { return AttributedString() }
        let lang = Language(raw: language)
        let lines = code.split(separator: "\n", omittingEmptySubsequences: false)
        var output = AttributedString()

        for (index, rawLine) in lines.enumerated() {
            let line = String(rawLine)
            switch lang {
            case .http: highlightHTTPLine(line, into: &output)
            case .yaml: highlightYAMLLine(line, into: &output)
            case .json, .python, .sql, .bash: scanTokens(Array(line), language: lang, into: &output)
            }
            if index < lines.count - 1 { append("\n", color: baseColor, to: &output) }
        }
        return output
    }

    private static func highlightHTTPLine(_ line: String, into output: inout AttributedString) {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("#") || trimmed.hasPrefix("//") {
            append(line, color: commentColor, to: &output)
            return
        }
        if let first = trimmed.split(separator: " ", maxSplits: 1).first,
           httpVerbs.contains(String(first)) || first.hasPrefix("HTTP/") {
            highlightHTTPStartLine(Array(line), into: &output)
            return
        }
        if let colon = line.firstIndex(of: ":"), !trimmed.hasPrefix("{"), !trimmed.hasPrefix("\"") {
            let header = String(line[..<colon])
            let cleanHeader = header.trimmingCharacters(in: .whitespaces)
            if !cleanHeader.isEmpty, cleanHeader.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }) {
                append(header, color: keyColor, to: &output)
                append(":", color: baseColor, to: &output)
                scanTokens(Array(line[line.index(after: colon)...]), language: .json, into: &output)
                return
            }
        }
        scanTokens(Array(line), language: .json, into: &output)
    }

    private static func highlightHTTPStartLine(_ chars: [Character], into output: inout AttributedString) {
        var i = 0
        var tokenIndex = 0
        while i < chars.count {
            let start = i
            if chars[i].isWhitespace {
                while i < chars.count, chars[i].isWhitespace { i += 1 }
                append(String(chars[start..<i]), color: baseColor, to: &output)
            } else {
                while i < chars.count, !chars[i].isWhitespace { i += 1 }
                let token = String(chars[start..<i])
                let color: Color = tokenIndex == 0 ? keywordColor
                    : token.allSatisfy(\.isNumber) ? numberColor
                    : (token.hasPrefix("/") || token.hasPrefix("http")) ? stringColor : baseColor
                append(token, color: color, to: &output)
                tokenIndex += 1
            }
        }
    }

    private static func highlightYAMLLine(_ line: String, into output: inout AttributedString) {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("#") { append(line, color: commentColor, to: &output); return }
        if trimmed == "---" || trimmed == "..." { append(line, color: keywordColor, to: &output); return }

        let chars = Array(line)
        var start = 0
        while start < chars.count, chars[start] == " " || chars[start] == "\t" { start += 1 }
        if start + 1 < chars.count, chars[start] == "-", chars[start + 1] == " " { start += 2 }

        if let colon = findYAMLKeyColon(in: chars, from: start) {
            if start > 0 { append(String(chars[0..<start]), color: baseColor, to: &output) }
            append(String(chars[start..<colon]), color: keyColor, to: &output)
            append(":", color: baseColor, to: &output)
            if colon + 1 < chars.count {
                scanTokens(Array(chars[(colon + 1)...]), language: .yaml, into: &output)
            }
            return
        }
        scanTokens(chars, language: .yaml, into: &output)
    }

    private static func scanTokens(_ chars: [Character], language: Language, into output: inout AttributedString) {
        var i = 0
        var baseBuffer = ""
        func flushBase() {
            if !baseBuffer.isEmpty {
                append(baseBuffer, color: baseColor, to: &output)
                baseBuffer.removeAll(keepingCapacity: true)
            }
        }

        while i < chars.count {
            let ch = chars[i]
            let isSlashComment = ch == "/" && i + 1 < chars.count && chars[i + 1] == "/" && (i == 0 || chars[i - 1] != ":")
            let isSQLDashComment = language == .sql && ch == "-" && i + 1 < chars.count && chars[i + 1] == "-"
            if ch == "#" || isSlashComment || isSQLDashComment {
                flushBase()
                append(String(chars[i...]), color: commentColor, to: &output)
                return
            }

            if language == .bash && ch == "$" {
                flushBase()
                if i + 1 < chars.count && chars[i + 1] == " " {
                    append("$", color: commentColor, to: &output); i += 1
                } else {
                    let start = i; i += 1
                    while i < chars.count, chars[i].isLetter || chars[i].isNumber || chars[i] == "_" || chars[i] == "{" || chars[i] == "}" { i += 1 }
                    append(String(chars[start..<i]), color: keyColor, to: &output)
                }
                continue
            }
            if ch == "\"" || (ch == "'" && language != .json) {
                flushBase()
                let quote = ch; let start = i; i += 1
                while i < chars.count {
                    if chars[i] == "\\", i + 1 < chars.count { i += 2 }
                    else if chars[i] == quote { i += 1; break }
                    else { i += 1 }
                }
                let isJSONKey = language == .json && quote == "\"" && nextNonSpaceIsColon(chars, from: i)
                append(String(chars[start..<i]), color: isJSONKey ? keyColor : stringColor, to: &output)
                continue
            }
            if language == .bash && ch == "-", (i == 0 || chars[i - 1].isWhitespace),
               i + 1 < chars.count, (chars[i + 1].isLetter || chars[i + 1] == "-") {
                flushBase()
                let start = i
                while i < chars.count, !chars[i].isWhitespace, chars[i] != "=" { i += 1 }
                append(String(chars[start..<i]), color: keyColor, to: &output)
                continue
            }
            if isNumberStart(chars, at: i) {
                flushBase()
                let start = i
                if chars[i] == "-" { i += 1 }
                while i < chars.count, chars[i].isNumber || chars[i] == "." || chars[i] == "_" { i += 1 }
                append(String(chars[start..<i]), color: numberColor, to: &output)
                continue
            }
            if ch.isLetter || ch == "_" {
                let start = i
                while i < chars.count, chars[i].isLetter || chars[i].isNumber || chars[i] == "_" { i += 1 }
                let word = String(chars[start..<i])
                if let tokenColor = classifyWord(word, chars: chars, endIndex: i, language: language) {
                    flushBase()
                    append(word, color: tokenColor, to: &output)
                } else { baseBuffer.append(word) }
                continue
            }
            baseBuffer.append(ch); i += 1
        }
        flushBase()
    }

    private static func classifyWord(_ word: String, chars: [Character], endIndex: Int, language: Language) -> Color? {
        if boolNulls.contains(word) { return numberColor }
        switch language {
        case .python:
            if pyKeywords.contains(word) { return keywordColor }
            let isKwArg = endIndex < chars.count && chars[endIndex] == "="
                && !(endIndex + 1 < chars.count && chars[endIndex + 1] == "=")
            return isKwArg ? keyColor : nil
        case .sql: return sqlKeywords.contains(word.uppercased()) ? keywordColor : nil
        case .bash: return bashKeywords.contains(word) ? keywordColor : nil
        case .yaml: return (word == "yes" || word == "no") ? keywordColor : nil
        case .json, .http: return nil
        }
    }

    private static func append(_ text: String, color: Color, to output: inout AttributedString) {
        guard !text.isEmpty else { return }
        var attributes = AttributeContainer()
        attributes[AttributeScopes.SwiftUIAttributes.ForegroundColorAttribute.self] = color
        output.append(AttributedString(text, attributes: attributes))
    }

    private static func findYAMLKeyColon(in chars: [Character], from start: Int) -> Int? {
        guard start < chars.count, chars[start] != "\"", chars[start] != "'" else { return nil }
        for idx in start..<chars.count {
            if chars[idx] == "#" { return nil }
            if chars[idx] == ":" {
                return ((idx + 1 == chars.count) || chars[idx + 1].isWhitespace) && idx > start ? idx : nil
            }
        }
        return nil
    }

    private static func nextNonSpaceIsColon(_ chars: [Character], from index: Int) -> Bool {
        var idx = index
        while idx < chars.count, chars[idx] == " " || chars[idx] == "\t" { idx += 1 }
        return idx < chars.count && chars[idx] == ":"
    }

    private static func isNumberStart(_ chars: [Character], at index: Int) -> Bool {
        if index > 0 && (chars[index - 1].isLetter || chars[index - 1] == "_") { return false }
        return chars[index].isNumber || (chars[index] == "-" && index + 1 < chars.count && chars[index + 1].isNumber)
    }
}
