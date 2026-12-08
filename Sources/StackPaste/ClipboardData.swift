import AppKit
import CryptoKit
import ImageIO
import UniformTypeIdentifiers

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var singleLine: String { split(whereSeparator: { $0.isNewline }).joined(separator: " ") }
}

enum ClipboardKind: String, CaseIterable, Codable, Identifiable {
    case text, link, email, code, color, image, file, phone, identity, bank, other

    var id: Self { self }
    var title: String {
        switch self {
        case .text: return L("kind.text")
        case .link: return L("kind.link")
        case .email: return L("kind.email")
        case .code: return L("kind.code")
        case .color: return L("kind.color")
        case .image: return L("kind.image")
        case .file: return L("kind.file")
        case .phone: return L("kind.phone")
        case .identity: return L("kind.identity")
        case .bank: return L("kind.bank")
        case .other: return L("kind.other")
        }
    }

    var icon: String {
        switch self {
        case .text: return "text.alignleft"
        case .link: return "globe"
        case .email: return "envelope"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .color: return "paintpalette"
        case .image: return "photo"
        case .file: return "doc"
        case .phone: return "phone"
        case .identity: return "person.text.rectangle"
        case .bank: return "creditcard"
        case .other: return "square.on.square"
        }
    }

    var isSensitive: Bool { [.phone, .identity, .bank].contains(self) }
    static let snippetKinds: [Self] = [.text, .link, .email, .code, .phone, .identity, .bank, .other]

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: raw) ?? .other
    }

    static func classify(_ text: String) -> Self {
        let value = text.trimmed
        guard !value.isEmpty else { return .text }
        if value.range(of: #"^\d{6}(?:18|19|20)\d{2}(?:0[1-9]|1[0-2])(?:0[1-9]|[12]\d|3[01])\d{3}[\dXx]$"#,
                       options: .regularExpression) != nil { return .identity }
        let compact = value.filter { !$0.isWhitespace && $0 != "-" }
        if compact.range(of: #"^(?:\+?86)?1[3-9]\d{9}$"#, options: .regularExpression) != nil { return .phone }
        if compact.range(of: #"^[0-9]{13,19}$"#, options: .regularExpression) != nil {
            let digits = compact.reversed().compactMap(\.wholeNumberValue)
            let check = digits.enumerated().reduce(0) { sum, digit in
                let weighted = digit.offset.isMultiple(of: 2) ? digit.element : digit.element * 2
                return sum + (weighted > 9 ? weighted - 9 : weighted)
            }
            if check.isMultiple(of: 10) { return .bank }
        }
        if !value.contains(where: \.isWhitespace) {
            if value.range(of: #"^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#,
                           options: .regularExpression) != nil { return .email }
            let address = value.lowercased().hasPrefix("www.") ? "https://" + value : value
            if let url = URL(string: address), ["http", "https", "ftp"].contains(url.scheme?.lowercased()),
               url.host != nil { return .link }
        }
        if parsedColor(value) != nil { return .color }
        if looksLikeCode(value) { return .code }
        return .text
    }

    static func parsedColor(_ text: String) -> NSColor? {
        let value = text.trimmed
        guard value.count <= 40 else { return nil }
        if value.hasPrefix("#") {
            let hex = String(value.dropFirst())
            guard hex.allSatisfy(\.isHexDigit) else { return nil }
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 1
            if hex.count == 3, let n = UInt32(hex, radix: 16) {
                r = CGFloat((n >> 8) & 0xF) / 15
                g = CGFloat((n >> 4) & 0xF) / 15
                b = CGFloat(n & 0xF) / 15
            } else if hex.count == 6, let n = UInt32(hex, radix: 16) {
                r = CGFloat((n >> 16) & 0xFF) / 255
                g = CGFloat((n >> 8) & 0xFF) / 255
                b = CGFloat(n & 0xFF) / 255
            } else if hex.count == 8, let n = UInt32(hex, radix: 16) {
                r = CGFloat((n >> 24) & 0xFF) / 255
                g = CGFloat((n >> 16) & 0xFF) / 255
                b = CGFloat((n >> 8) & 0xFF) / 255
                a = CGFloat(n & 0xFF) / 255
            } else { return nil }
            return NSColor(srgbRed: r, green: g, blue: b, alpha: a)
        }
        let lower = value.lowercased()
        if (lower.hasPrefix("rgb(") || lower.hasPrefix("rgba(")) && lower.hasSuffix(")") {
            let start = lower.index(lower.firstIndex(of: "(")!, offsetBy: 1)
            let end = lower.index(before: lower.endIndex)
            let parts = lower[start..<end].split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            guard (parts.count == 3 || parts.count == 4),
                  let r = Double(parts[0]), let g = Double(parts[1]), let b = Double(parts[2]),
                  (0...255).contains(r), (0...255).contains(g), (0...255).contains(b) else { return nil }
            let a = parts.count == 4 ? (Double(parts[3]) ?? -1) : 1
            guard (0...1).contains(a) else { return nil }
            return NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a)
        }
        return nil
    }

    private static func looksLikeCode(_ value: String) -> Bool {
        let trimmed = value.trimmed
        guard !trimmed.isEmpty else { return false }

        // 1. Markdown fenced code blocks or Unix shebang
        if trimmed.hasPrefix("```") || trimmed.hasPrefix("#!/") { return true }

        // 2. Valid JSON object or array
        if trimmed.count >= 2 && ((trimmed.hasPrefix("{") && trimmed.hasSuffix("}")) || (trimmed.hasPrefix("[") && trimmed.hasSuffix("]"))),
           let data = trimmed.data(using: .utf8),
           (try? JSONSerialization.jsonObject(with: data)) != nil {
            return true
        }

        // 3. LaTeX / BibTeX
        let latexMarkers = ["\\begin{", "\\end{", "\\cite{", "\\section{", "\\usepackage{", "\\documentclass",
                            "@article{", "@inproceedings{", "@book{", "@misc{"]
        if latexMarkers.contains(where: { trimmed.contains($0) }) { return true }

        // 4. HTML / XML / JSX tags
        if trimmed.hasPrefix("<") && trimmed.hasSuffix(">") &&
           (trimmed.range(of: #"</[A-Za-z][A-Za-z0-9:_-]*\s*>"#, options: .regularExpression) != nil
            || trimmed.range(of: #"<[A-Za-z][A-Za-z0-9:_-]*[^>]*/>"#, options: .regularExpression) != nil
            || trimmed.lowercased().hasPrefix("<!doctype")) {
            return true
        }

        // Helper: strip quoted string literals ("...", '...', `...`) and comments (//..., /*...*/, # ...)
        // so Chinese strings/comments inside real code are allowed, while unquoted Chinese chat prose
        // (e.g. "git clone一下这些内容", "import 一下这个包") is reliably rejected as natural text!
        func stripStringsAndComments(_ input: String) -> String {
            var out = input
            let patterns = [
                #"/\*[\s\S]*?\*/"#,
                #"//[^\n]*"#,
                #"(?m)(?:^|\s)#(?:\s|$)[^\n]*"#,
                #""(?:\\.|[^"\\\n])*""#,
                #"'(?:\\.|[^'\\\n])*'"#,
                #"`(?:\\.|[^`\\])*`"#
            ]
            for pattern in patterns {
                out = out.replacingOccurrences(of: pattern, with: " ", options: .regularExpression)
            }
            return out
        }

        func containsCJK(_ text: String) -> Bool {
            text.unicodeScalars.contains { scalar in
                let v = scalar.value
                return (0x4E00...0x9FFF).contains(v) || (0x3400...0x4DBF).contains(v)
                    || (0x3040...0x30FF).contains(v) || (0xAC00...0xD7AF).contains(v)
            }
        }

        let bareCode = stripStringsAndComments(trimmed)
        let hasChineseSentencePunct = bareCode.contains("。") || bareCode.contains("？")
            || bareCode.contains("！") || bareCode.contains("，") || bareCode.contains("、")

        // Check whether unquoted, non-path tokens contain CJK prose (e.g. "git clone一下这些内容")
        let bareTokens = bareCode.split(whereSeparator: \.isWhitespace).map(String.init)
        let hasUnquotedNonPathCJK = bareTokens.contains { token in
            // Allow filesystem paths containing CJK (e.g. ~/Documents/项目, ./文档/a.txt)
            guard !token.contains("/") else { return false }
            return containsCJK(token)
        }

        // 5. SQL statements (case-insensitive, single or multi-line)
        let upper = bareCode.trimmed.uppercased()
        if !hasUnquotedNonPathCJK && !hasChineseSentencePunct &&
           ((upper.hasPrefix("SELECT ") && upper.contains(" FROM "))
            || upper.hasPrefix("INSERT INTO ")
            || (upper.hasPrefix("UPDATE ") && upper.contains(" SET "))
            || upper.hasPrefix("DELETE FROM ")
            || upper.hasPrefix("CREATE TABLE ")
            || upper.hasPrefix("ALTER TABLE ")
            || upper.hasPrefix("DROP TABLE ")
            || (upper.hasPrefix("WITH ") && upper.contains(" AS ("))) {
            return true
        }

        let lines = trimmed.split(whereSeparator: \.isNewline).map(String.init)
        let firstLine = lines.first?.trimmed ?? ""

        // 6. C / C++ / Obj-C preprocessor directives
        if lines.contains(where: { line in
            let t = line.trimmed
            return t.hasPrefix("#include ") || t.hasPrefix("#define ") || t.hasPrefix("#import ") || t.hasPrefix("#pragma ")
        }) && !hasUnquotedNonPathCJK { return true }

        // 7. Common shell / CLI commands (strictly reject unquoted CJK chat & natural English sentences!)
        let cmdLine = (firstLine.hasPrefix("$ ") || firstLine.hasPrefix("% ")) ? String(firstLine.dropFirst(2)).trimmed : firstLine
        let unambiguousCLI: Set<String> = [
            "git", "npm", "npx", "pnpm", "yarn", "bun", "pip", "pip3", "uv", "conda", "mamba", "brew",
            "curl", "wget", "ssh", "scp", "rsync", "docker", "podman", "kubectl", "helm", "terraform",
            "python3", "swiftc", "xcodebuild", "cargo", "rustc", "javac", "gcc", "g++", "clang", "cmake",
            "sudo", "chmod", "chown", "mkdir", "rm", "ls", "rg", "sed", "awk", "tar", "unzip",
            "lsof", "ffmpeg", "sqlite3", "psql", "mysql", "redis-cli", "adb", "xcrun"
        ]
        let ambiguousCLI: Set<String> = [
            "python", "node", "deno", "ruby", "go", "swift", "java", "make", "cd", "cp", "mv",
            "cat", "grep", "find", "export", "echo", "kill", "ps", "gh"
        ]
        let firstCmdTokens = cmdLine.split(whereSeparator: \.isWhitespace).map(String.init)
        if !hasUnquotedNonPathCJK && !hasChineseSentencePunct, let cmd = firstCmdTokens.first, firstCmdTokens.count >= 2 {
            let rest = cmdLine.dropFirst(cmd.count).trimmingCharacters(in: .whitespaces)
            let hasCLISignal = rest.contains("-") || rest.contains("/") || rest.contains(".")
                || rest.contains("=") || rest.contains("$") || rest.contains("|")
                || rest.contains(">") || rest.contains("&&") || rest.contains("~")
            if unambiguousCLI.contains(cmd) {
                // Reject plain English sentences after unambiguous tools (e.g. "git is a version control tool")
                let proseStopWords: Set<String> = ["is", "are", "was", "were", "can", "will", "should", "has", "have", "does", "not"]
                let second = firstCmdTokens[1].lowercased()
                if !proseStopWords.contains(second) { return true }
            } else if ambiguousCLI.contains(cmd) {
                let knownSubcommands: Set<String> = ["run", "build", "test", "mod", "get", "install", "clean", "all", "init", "pr", "issue", "repo"]
                let second = firstCmdTokens[1].lowercased()
                if hasCLISignal || knownSubcommands.contains(second) { return true }
            }
        }

        // If bare code (outside strings/comments/paths) contains CJK words, it's mixed-language tech chat, not code.
        if hasUnquotedNonPathCJK || hasChineseSentencePunct { return false }

        // 8. Single-line code statements (declarations, assignments with syntax, function/method calls)
        let strongLineStartKeywords = [
            "func ", "def ", "async def ", "class ", "struct ", "enum ", "protocol ", "interface ", "type ",
            "import ", "export ", "const ", "let ", "var ", "public ", "private ", "protected ", "static ",
            "override ", "return ", "package ", "namespace ", "using ", "fn ", "pub fn ", "impl ",
            "int ", "float ", "double ", "char ", "bool ", "void ", "auto ", "local "
        ]
        if lines.count == 1 {
            if strongLineStartKeywords.contains(where: { firstLine.hasPrefix($0) }) {
                let hasSyntax = firstLine.contains("(") || firstLine.contains("=") || firstLine.contains("{")
                    || firstLine.contains(":") || firstLine.contains(";") || firstLine.contains(".")
                    || firstLine.hasPrefix("import ") || firstLine.hasPrefix("package ") || firstLine.hasPrefix("using ")
                if hasSyntax { return true }
            }
            if firstLine.hasPrefix("from ") && firstLine.contains(" import ") { return true }
            // Semicolon-terminated code expression
            if firstLine.hasSuffix(";") && (firstLine.contains("=") || firstLine.contains("(") || firstLine.contains("->") || firstLine.contains("::")) {
                return true
            }
            // Direct function / method call like print("hi"), console.log(x), df.groupby('a').mean()
            if firstLine.range(of: #"^[A-Za-z_][A-Za-z0-9_]*(\.[A-Za-z_][A-Za-z0-9_]*|\([^)]*\)|\[[^\]]*\])*\([^)]*\)\s*;?$"#,
                               options: .regularExpression) != nil {
                return true
            }
            // Assignment with code RHS like x = [1, 2, 3], a = foo(b)
            if firstLine.range(of: #"^[A-Za-z_][A-Za-z0-9_.\[\]]*\s*([+\-*/]?=)\s*(\[|\{|\(|[A-Za-z_][A-Za-z0-9_.]*\(|["'`])"#,
                               options: .regularExpression) != nil {
                return true
            }
            return false
        }

        // 9. Multi-line weighted structural scoring (requires at least one concrete syntactic code signal)
        var score = 0
        var hasCodeSyntax = false

        let multiStartKeywords = strongLineStartKeywords + [
            "from ", "if ", "if(", "elif ", "else:", "else {", "for ", "for(", "while ", "while(",
            "switch ", "case ", "try:", "try {", "catch ", "except", "finally", "with ", "async ", "await ",
            "print(", "printf(", "println(", "console.", "fmt.", "std::", "SELECT ", "FROM ", "WHERE "
        ]
        var keywordHits = 0
        var semicolonOrBraceLines = 0
        var indentedLines = 0
        var commentLines = 0
        var cssPropLines = 0

        for line in lines {
            let t = line.trimmed
            if t.isEmpty { continue }
            if line.hasPrefix("  ") || line.hasPrefix("\t") { indentedLines += 1 }
            if t.hasPrefix("//") || t.hasPrefix("/*") || t.hasPrefix("* ") || t.hasPrefix("# ") || t.hasPrefix("-- ") {
                commentLines += 1
            }
            if multiStartKeywords.contains(where: { t.hasPrefix($0) }) { keywordHits += 1 }
            if t.hasSuffix("{") || t.hasSuffix("}") || t.hasSuffix(";") || t.hasSuffix("):") || t.hasSuffix("),") || t.hasSuffix("],") || t.hasSuffix("},") {
                semicolonOrBraceLines += 1
                hasCodeSyntax = true
            }
            if t.range(of: #"^[a-z-]+\s*:\s*[^;]+;$"#, options: .regularExpression) != nil {
                cssPropLines += 1
                hasCodeSyntax = true
            }
        }

        score += min(6, keywordHits * 2)
        if semicolonOrBraceLines >= 2 { score += 3 }
        else if semicolonOrBraceLines == 1 { score += 1 }
        if cssPropLines >= 1 && trimmed.contains("{") && trimmed.contains("}") { score += 3 }
        if indentedLines >= 1 { score += 1 }
        if commentLines >= 1 { score += 1 }

        let codeOperators = ["=>", "->", "::", "===", "!==", "==", "!=", "<=", ">=", "&&", "||", "+=", "-=", "??", "/*", "*/", "// "]
        let opHits = codeOperators.filter { trimmed.contains($0) }.count
        if opHits > 0 {
            score += min(4, opHits)
            hasCodeSyntax = true
        }

        if trimmed.range(of: #"[A-Za-z_][A-Za-z0-9_]*\s*\([^)\n]*\)"#, options: .regularExpression) != nil {
            score += 1
            hasCodeSyntax = true
        }
        if trimmed.range(of: #"(?m)^\s*[A-Za-z_][A-Za-z0-9_.]*\s*=\s*\S"#, options: .regularExpression) != nil {
            score += 1
            hasCodeSyntax = true
        }
        if trimmed.contains("{") && trimmed.contains("}") {
            score += 1
            hasCodeSyntax = true
        }

        return hasCodeSyntax && score >= 3
    }

    static func mergeHardLineBreaks(_ text: String) -> String {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let paragraphs = normalized.components(separatedBy: "\n\n")
        func isCJK(_ scalar: UnicodeScalar?) -> Bool {
            guard let v = scalar?.value else { return false }
            return (0x4E00...0x9FFF).contains(v) || (0x3400...0x4DBF).contains(v)
                || (0x3000...0x303F).contains(v) || (0xFF00...0xFFEF).contains(v)
        }
        return paragraphs.map { paragraph in
            let lines = paragraph.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            var result = ""
            for line in lines {
                if result.isEmpty {
                    result = line
                } else if result.hasSuffix("-") && !result.hasSuffix("--") {
                    result.removeLast()
                    result += line
                } else if isCJK(result.unicodeScalars.last) || isCJK(line.unicodeScalars.first) {
                    result += line
                } else {
                    result += " " + line
                }
            }
            return result
        }.filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    static func mask(_ text: String) -> String {
        let letters = text.filter { !$0.isWhitespace }
        return letters.count > 4 ? "••••  \(letters.suffix(4))" : "••••"
    }

    static func safePreview(_ text: String) -> String {
        let pattern = #"(?<![0-9])(?:\+?86[ -]?)?(?:[0-9][ -]?){10,18}[0-9Xx](?![0-9])"#
        return text.replacingOccurrences(of: pattern, with: "••••", options: .regularExpression).singleLine
    }
}

struct ClipboardPayload: Codable, Equatable {
    struct Representation: Codable, Equatable {
        let type: String
        let data: Data
    }
    let items: [[Representation]]

    init(items: [[Representation]]) { self.items = items }

    init(text: String) {
        items = [[Representation(type: NSPasteboard.PasteboardType.string.rawValue, data: Data(text.utf8))]]
    }

    enum Read {
        case payload(ClipboardPayload), empty, protected, unavailable
    }

    static func inspect(_ board: NSPasteboard) -> Read {
        if #available(macOS 15.4, *), board.accessBehavior == .alwaysDeny { return .unavailable }
        let items = board.pasteboardItems ?? []
        let omitted: Set<String> = ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "org.nspasteboard.AutoGeneratedType"]
        guard !items.contains(where: { item in item.types.contains { omitted.contains($0.rawValue) } }) else {
            return .protected
        }
        guard !items.isEmpty else { return (board.types ?? []).isEmpty ? .empty : .unavailable }
        let decoded = items.map { item in
            item.types.compactMap { type in item.data(forType: type).map { Representation(type: type.rawValue, data: $0) } }
        }
        guard decoded.allSatisfy({ !$0.isEmpty }) else { return .unavailable }
        return .payload(ClipboardPayload(items: decoded))
    }

    func write(to board: NSPasteboard) -> Bool {
        let writable = items.map { representations in
            let item = NSPasteboardItem()
            for representation in representations {
                item.setData(representation.data, forType: NSPasteboard.PasteboardType(representation.type))
            }
            return item
        }
        board.clearContents()
        return writable.isEmpty || board.writeObjects(writable)
    }

    init(file: URL) {
        items = [[Representation(type: NSPasteboard.PasteboardType.fileURL.rawValue, data: Data(file.absoluteString.utf8))]]
    }

    var splitText: [String] {
        splitParts(using: .line)
    }

    var explicitSplitLines: [String] {
        splitParts(using: .line, allowNonText: true)
    }

    func splitParts(using rule: SplitRule, customDelimiters: [String] = [","],
                    keepDelimiter: Bool = false, allowNonText: Bool = false) -> [String] {
        guard rule != .off else { return [] }
        let sourceText: String?
        if allowNonText {
            sourceText = previewText
        } else {
            guard items.count == 1, detectedKind == .text else { return [] }
            sourceText = plainText
        }
        guard let text = sourceText, !text.trimmed.isEmpty else { return [] }
        let parts = rule.split(text, customDelimiters: customDelimiters, keepDelimiter: keepDelimiter)
        return parts.count >= 2 ? parts : []
    }

    var webPreviewURL: URL? {
        let candidate = sourceAddress
            ?? values(for: .URL).compactMap(Self.address).first
            ?? plainText.flatMap(Self.address)
        guard let url = candidate, let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https", url.host != nil else { return nil }
        return url
    }

    var imagePixelSize: CGSize? {
        let readOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        func inspect(_ source: CGImageSource) -> CGSize? {
            guard let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                  let width = props[kCGImagePropertyPixelWidth] as? CGFloat,
                  let height = props[kCGImagePropertyPixelHeight] as? CGFloat else { return nil }
            return CGSize(width: width, height: height)
        }
        for item in items.joined() where UTType(item.type)?.conforms(to: .image) == true {
            if let source = CGImageSourceCreateWithData(item.data as CFData, readOptions),
               let size = inspect(source) { return size }
        }
        for url in files where Self.isImageFile(url) {
            if let source = CGImageSourceCreateWithURL(url as CFURL, readOptions),
               let size = inspect(source) { return size }
        }
        return nil
    }

    var plainText: String? { values(for: .string).first }

    var previewText: String? {
        let strings = values(for: .string)
        if !strings.isEmpty { return strings.joined(separator: "\n") }
        let links = values(for: .URL)
        if !links.isEmpty { return links.joined(separator: "\n") }
        for item in items.joined() {
            if item.type == NSPasteboard.PasteboardType.rtf.rawValue,
               let text = NSAttributedString(rtf: item.data, documentAttributes: nil)?.string { return text }
            if item.type == NSPasteboard.PasteboardType.rtfd.rawValue,
               let text = NSAttributedString(rtfd: item.data, documentAttributes: nil)?.string { return text }
        }
        return nil
    }

    var fromUniversalClipboard: Bool { items.joined().contains { $0.type == "com.apple.is-remote-clipboard" } }

    func forPaste(style: PasteTextStyle) -> ClipboardPayload? {
        guard style == .plain, files.isEmpty, detectedKind != .image else { return self }
        let textTypes: Set<String> = [NSPasteboard.PasteboardType.string.rawValue, NSPasteboard.PasteboardType.rtf.rawValue,
                                      NSPasteboard.PasteboardType.rtfd.rawValue, NSPasteboard.PasteboardType.html.rawValue]
        guard items.joined().contains(where: { textTypes.contains($0.type) }) else { return self }
        var plainItems: [[Representation]] = []
        for item in items {
            let stringType = NSPasteboard.PasteboardType.string.rawValue
            if let string = item.first(where: { $0.type == stringType }) {
                plainItems.append([string])
            } else if let rtf = item.first(where: { $0.type == NSPasteboard.PasteboardType.rtf.rawValue }),
                      let text = NSAttributedString(rtf: rtf.data, documentAttributes: nil)?.string {
                plainItems.append(ClipboardPayload(text: text).items[0])
            } else if let rtfd = item.first(where: { $0.type == NSPasteboard.PasteboardType.rtfd.rawValue }),
                      let text = NSAttributedString(rtfd: rtfd.data, documentAttributes: nil)?.string {
                plainItems.append(ClipboardPayload(text: text).items[0])
            } else if item.contains(where: { textTypes.contains($0.type) }) {
                return nil
            } else {
                plainItems.append(item)
            }
        }
        return ClipboardPayload(items: plainItems)
    }
    var files: [URL] { values(for: .fileURL).compactMap(URL.init(string:)).filter(\.isFileURL) }
    var sourceBundle: String? { values(for: .init("org.nspasteboard.source")).first?.trimmed }

    static func address(_ text: String) -> URL? {
        let text = text.trimmed
        let value = text.lowercased().hasPrefix("www.") ? "https://" + text : text
        guard !value.contains(where: \.isWhitespace), let url = URL(string: value),
              let scheme = url.scheme?.lowercased() else { return nil }
        if scheme == "file", url.isFileURL, url.path.hasPrefix("/"), url.host == nil || url.host == "localhost" { return url }
        return ["http", "https", "ftp"].contains(scheme) && url.host != nil ? url : nil
    }

    var contentFingerprint: String {
        var digest = SHA256()
        func add(_ data: Data) {
            var count = UInt64(data.count).bigEndian
            digest.update(data: withUnsafeBytes(of: &count) { Data($0) })
            digest.update(data: data)
        }
        func addText(_ value: String) { add(Data(value.precomposedStringWithCanonicalMapping.utf8)) }
        if !files.isEmpty {
            addText("files")
            for file in files { addText(file.standardizedFileURL.path) }
        } else if let image = items.joined().first(where: { UTType($0.type)?.conforms(to: .image) == true }) {
            addText("image")
            add(image.data)
        } else if let text = plainText ?? values(for: .URL).first {
            addText("text")
            addText(text)
        } else {
            addText("representations")
            for item in items {
                addText("item")
                for representation in item.sorted(by: { $0.type < $1.type }) {
                    addText(representation.type)
                    add(representation.data)
                }
            }
        }
        return Data(digest.finalize()).base64EncodedString()
    }

    static func displayAddress(_ address: URL) -> String {
        if address.isFileURL { return ClipboardKind.safePreview(address.path) }
        var parts = URLComponents(url: address, resolvingAgainstBaseURL: false)
        parts?.user = nil
        parts?.password = nil
        parts?.query = nil
        parts?.fragment = nil
        return ClipboardKind.safePreview(parts?.string ?? address.host ?? "")
    }

    var sourceAddress: URL? {
        for representation in items.joined() where representation.type == "Apple Web Archive pasteboard type" || representation.type == "com.apple.webarchive" {
            let dictionary = (try? PropertyListSerialization.propertyList(from: representation.data, format: nil)) as? [String: Any]
            if let main = dictionary?["WebMainResource"] as? [String: Any],
               let value = main["WebResourceURL"] as? String, let address = Self.address(value) { return address }
        }
        if let html = values(for: .html).first,
           let line = html.split(whereSeparator: \.isNewline).prefix(12).first(where: { $0.hasPrefix("SourceURL:") }),
           let url = Self.address(String(line.dropFirst("SourceURL:".count))) { return url }
        return files.first ?? values(for: .URL).compactMap(Self.address).first ?? plainText.flatMap(Self.address)
    }

    static func isImageFile(_ url: URL) -> Bool { UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true }

    func thumbnail(maxPixels: Int = 192) -> NSImage? {
        let options: [CFString: Any] = [kCGImageSourceThumbnailMaxPixelSize: maxPixels, kCGImageSourceCreateThumbnailFromImageAlways: true,
                                       kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceShouldCacheImmediately: true]
        let readOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        for item in items.joined() where UTType(item.type)?.conforms(to: .image) == true {
            if let source = CGImageSourceCreateWithData(item.data as CFData, readOptions),
               let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                return NSImage(cgImage: image, size: .zero)
            }
        }
        for url in files where Self.isImageFile(url) {
            if let source = CGImageSourceCreateWithURL(url as CFURL, readOptions),
               let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                return NSImage(cgImage: image, size: .zero)
            }
        }
        return nil
    }

    var byteCount: Int { items.joined().reduce(0) { $0 + $1.data.count } }

    var hasImageRepresentation: Bool {
        items.joined().contains { UTType($0.type)?.conforms(to: .image) == true }
    }

    var hasTextRepresentation: Bool {
        if let text = values(for: .string).first, !text.trimmed.isEmpty { return true }
        if !values(for: .URL).isEmpty { return true }
        return items.joined().contains {
            $0.type == NSPasteboard.PasteboardType.rtf.rawValue || $0.type == NSPasteboard.PasteboardType.html.rawValue
        }
    }

    var detectedKind: ClipboardKind {
        let files = self.files
        let hasImage = hasImageRepresentation
        if !files.isEmpty {
            return files.allSatisfy(Self.isImageFile) || (files.count == 1 && hasImage) ? .image : .file
        }
        if hasImage { return .image }
        if values(for: .URL).contains(where: { URL(string: $0)?.host != nil }) { return .link }
        if let text = values(for: .string).first, !text.trimmed.isEmpty { return .classify(text) }
        if items.joined().contains(where: { [$0.type == NSPasteboard.PasteboardType.rtf.rawValue,
                                            $0.type == NSPasteboard.PasteboardType.html.rawValue].contains(true) }) { return .text }
        return .other
    }

    func preview(as kind: ClipboardKind) -> String {
        let plain = values(for: .string).first ?? ""
        if kind.isSensitive { return ClipboardKind.mask(plain) }
        switch kind {
        case .file:
            let files = values(for: .fileURL).compactMap { URL(string: $0)?.lastPathComponent }
            return files.map(ClipboardKind.safePreview).joined(separator: L("clip.fileJoiner"))
        case .link:
            return ClipboardKind.safePreview(values(for: .URL).first ?? plain)
        case .image:
            return files.isEmpty ? L("clip.imagePlaceholder") : files.map { ClipboardKind.safePreview($0.lastPathComponent) }.joined(separator: L("clip.fileJoiner"))
        default:
            return ClipboardKind.safePreview(String(plain.prefix(360))).trimmed
        }
    }

    private func values(for type: NSPasteboard.PasteboardType) -> [String] {
        items.compactMap { representations in
            representations.first { $0.type == type.rawValue }.flatMap { String(data: $0.data, encoding: .utf8) }
        }
    }
}

struct Clip: Codable, Identifiable {
    let id: UUID
    let kind: ClipboardKind
    let title: String
    var source: String
    var date: Date
    let byteCount: Int?
    var sourceBundle: String?
    let sourceAddress: String?
    let fingerprint: String?
    let parentCopyID: UUID?
    var sourceDevice: String?
    var copiedInMode: PasteMode?
    var pinned: Bool?
    var pageTitle: String?
    var copyCount: Int?

    var isPinned: Bool { pinned == true }
    var totalCopies: Int { max(1, copyCount ?? 1) }

    var displayKind: ClipboardKind {
        guard kind == .file else { return kind }
        let reference = sourceAddress.flatMap(URL.init(string:)) ?? URL(fileURLWithPath: title)
        return ClipboardPayload.isImageFile(reference) ? .image : .file
    }

    var colorSwatch: NSColor? {
        displayKind == .color ? ClipboardKind.parsedColor(title) : nil
    }

    var webURL: URL? {
        guard displayKind == .link else { return nil }
        let candidate = sourceAddress.flatMap(ClipboardPayload.address) ?? ClipboardPayload.address(title)
        guard let url = candidate, let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https", url.host != nil else { return nil }
        return url
    }

    func matches(_ keyword: String) -> Bool {
        keyword.isEmpty || [title, pageTitle ?? "", source, displayKind.title, sourceAddress ?? "", sourceDevice ?? ""]
            .contains { $0.localizedCaseInsensitiveContains(keyword) }
    }

    init(payload: ClipboardPayload, source: String, bundle: String? = nil, address: URL? = nil,
         title: String? = nil, kind: ClipboardKind? = nil, date: Date = .now, parentCopyID: UUID? = nil,
         sourceDevice: String? = nil, copiedInMode: PasteMode? = nil, pinned: Bool? = nil, pageTitle: String? = nil,
         copyCount: Int? = nil) {
        id = UUID()
        self.kind = kind ?? payload.detectedKind
        let preview = payload.preview(as: self.kind)
        self.title = title ?? (preview.isEmpty ? self.kind.title : String(preview.prefix(240)))
        self.source = source
        sourceBundle = bundle ?? payload.sourceBundle
        sourceAddress = (address ?? payload.sourceAddress)?.absoluteString
        self.date = date
        byteCount = payload.byteCount
        fingerprint = payload.contentFingerprint
        self.parentCopyID = parentCopyID
        self.sourceDevice = sourceDevice
        self.copiedInMode = copiedInMode
        self.pinned = pinned
        self.pageTitle = pageTitle
        self.copyCount = copyCount
    }
}

struct Snippet: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var kind: ClipboardKind = .text
    var value = ""

    var preview: String { kind.isSensitive ? ClipboardKind.mask(value) : ClipboardKind.safePreview(value) }
}

struct Composition: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var components: [UUID] = []
    static let limit = 20

    mutating func move(_ id: UUID, by offset: Int) {
        guard let start = components.firstIndex(of: id), components.indices.contains(start + offset) else { return }
        components.swapAt(start, start + offset)
    }
}

enum PasteMode: String, Codable, CaseIterable, Identifiable {
    case stack, classic
    var id: Self { self }
    var title: String { self == .stack ? L("mode.stack") : L("mode.classic") }
}

enum StackOrder: String, Codable, CaseIterable, Identifiable {
    case lifo, fifo
    var id: Self { self }
    var title: String { self == .lifo ? L("order.lifo") : L("order.fifo") }
    var shortTitle: String { self == .lifo ? L("order.lifo.short") : L("order.fifo.short") }
    var detail: String {
        self == .lifo ? L("order.lifo.detail") : L("order.fifo.detail")
    }
    var icon: String { self == .lifo ? "arrow.uturn.up" : "arrow.down.to.line" }
}

enum ModeSwitchClipboardPolicy: String, Codable, CaseIterable, Identifiable {
    case isolate, keepLatest
    var id: Self { self }
    var title: String { self == .isolate ? L("switchPolicy.isolate") : L("switchPolicy.latest") }
    var detail: String {
        self == .isolate
            ? L("switchPolicy.isolate.detail")
            : L("switchPolicy.latest.detail")
    }
}

enum StackDuplicatePolicy: String, Codable, CaseIterable, Identifiable {
    case incrementUses, appendNew, deduplicate
    var id: Self { self }
    var title: String {
        switch self {
        case .incrementUses: return L("dupPolicy.increment")
        case .appendNew: return L("dupPolicy.append")
        case .deduplicate: return L("dupPolicy.dedupe")
        }
    }
    var detail: String {
        switch self {
        case .incrementUses: return L("dupPolicy.increment.detail")
        case .appendNew: return L("dupPolicy.append.detail")
        case .deduplicate: return L("dupPolicy.dedupe.detail")
        }
    }
}

enum SplitRule: String, Codable, CaseIterable, Identifiable {
    case off, line, paragraph, sentence, tab, custom

    static let maxAutoSplitCount = 100
    static let activeCases: [Self] = [.line, .paragraph, .sentence, .tab, .custom]
    static let quickDelimiters: [(label: String, value: String)] = [
        ("。", "。"), ("！", "！"), ("？", "？"), ("，", "，"), (",", ","), ("、", "、"),
        ("；", "；"), (";", ";"), ("|", "|"), ("/", "/"), ("---", "---"), ("\\t", "\\t")
    ]
    static var quickDelimiterGroups: [(label: String, symbols: [String], keep: Bool)] {
        [
            (L("split.preset.cjkEnd"), ["。", "！", "？"], true),
            (L("split.preset.enEnd"), [".", "!", "?"], true),
            (L("split.preset.comma"), [",", "，", "、"], false),
            (L("split.preset.semicolon"), [";", "；"], false)
        ]
    }

    var id: Self { self }

    var title: String {
        switch self {
        case .off: return L("split.off")
        case .line: return L("split.line")
        case .paragraph: return L("split.paragraph")
        case .sentence: return L("split.sentence")
        case .tab: return L("split.tab")
        case .custom: return L("split.custom")
        }
    }

    func pillTitle(customDelimiters: [String]) -> String {
        switch self {
        case .off: return L("split.off.short")
        case .line: return L("split.line.short")
        case .paragraph: return L("split.paragraph.short")
        case .sentence: return L("split.sentence.short")
        case .tab: return L("split.tab.short")
        case .custom:
            let shown = Self.summaryDelimiters(customDelimiters)
            return shown.isEmpty ? L("split.custom.short") : L("split.custom.shortFmt", shown)
        }
    }

    var detail: String {
        switch self {
        case .off: return L("split.off.detail")
        case .line: return L("split.line.detail")
        case .paragraph: return L("split.paragraph.detail")
        case .sentence: return L("split.sentence.detail")
        case .tab: return L("split.tab.detail")
        case .custom: return L("split.custom.detail")
        }
    }

    var icon: String {
        switch self {
        case .off: return "rectangle.split.1x2"
        case .line: return "text.line.first.and.arrowtriangle.forward"
        case .paragraph: return "paragraphsign"
        case .sentence: return "text.quote"
        case .tab: return "tablecells"
        case .custom: return "scissors"
        }
    }

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: raw) ?? .off
    }

    static func displayDelimiter(_ raw: String) -> String {
        raw.replacingOccurrences(of: "\t", with: "\\t").replacingOccurrences(of: "\n", with: "\\n")
    }

    static func summaryDelimiters(_ delimiters: [String]) -> String {
        let visible = delimiters.filter { !$0.isEmpty }.map(displayDelimiter)
        if visible.isEmpty { return "" }
        if visible.count <= 3 { return visible.joined(separator: " ") }
        return visible.prefix(3).joined(separator: " ") + "…"
    }

    static func unescapeDelimiter(_ raw: String) -> String {
        raw.replacingOccurrences(of: "\\t", with: "\t").replacingOccurrences(of: "\\n", with: "\n")
    }

    func split(_ text: String, customDelimiter: String) -> [String] {
        split(text, customDelimiters: [customDelimiter], keepDelimiter: false)
    }

    func split(_ text: String, customDelimiters: [String] = [","], keepDelimiter: Bool = false) -> [String] {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        switch self {
        case .off:
            return []
        case .line:
            return normalized.split(whereSeparator: \.isNewline).map(String.init).filter { !$0.trimmed.isEmpty }
        case .paragraph:
            return Self.splitParagraphs(normalized)
        case .sentence:
            return Self.splitSentences(normalized)
        case .tab:
            var cells: [String] = []
            for row in normalized.split(whereSeparator: \.isNewline) {
                for cell in row.split(separator: "\t", omittingEmptySubsequences: false) {
                    let cleaned = String(cell).trimmed
                    if !cleaned.isEmpty { cells.append(cleaned) }
                }
            }
            return cells
        case .custom:
            return Self.splitByDelimiters(normalized, delimiters: customDelimiters, keepDelimiter: keepDelimiter)
        }
    }

    /// Multi-delimiter split: any symbol in `delimiters` acts at the same level.
    /// Longer delimiters are checked before shorter ones (e.g. `---` before `-`).
    static func splitByDelimiters(_ text: String, delimiters: [String], keepDelimiter: Bool = false) -> [String] {
        let active = Array(Set(delimiters.map(unescapeDelimiter).filter { !$0.isEmpty }))
            .sorted { $0.count > $1.count }
        guard !active.isEmpty else { return [] }
        let closingWrappers: Set<Character> = ["”", "’", "」", "』", "》", "）", "】", ")", "]", "\"", "'"]
        let chars = Array(text)
        let delimiterChars = active.map(Array.init)
        var results: [String] = []
        var start = 0
        var i = 0

        while i < chars.count {
            var matchedLength = 0
            for d in delimiterChars {
                if i + d.count <= chars.count && Array(chars[i..<(i + d.count)]) == d {
                    matchedLength = d.count
                    break
                }
            }
            if matchedLength > 0 {
                var end = i + matchedLength
                if keepDelimiter {
                    // Consume immediately stacked delimiters (e.g. ？！) and closing quotes (e.g. 。”)
                    while end < chars.count {
                        if let nextLen = delimiterChars.first(where: { end + $0.count <= chars.count && Array(chars[end..<(end + $0.count)]) == $0 })?.count {
                            end += nextLen
                        } else if closingWrappers.contains(chars[end]) {
                            end += 1
                        } else {
                            break
                        }
                    }
                    let piece = String(chars[start..<end]).trimmed
                    if !piece.isEmpty { results.append(piece) }
                } else {
                    let piece = String(chars[start..<i]).trimmed
                    if !piece.isEmpty { results.append(piece) }
                }
                i = end
                while i < chars.count && chars[i].isWhitespace && !chars[i].isNewline { i += 1 }
                start = i
            } else {
                i += 1
            }
        }
        if start < chars.count {
            let tail = String(chars[start..<chars.count]).trimmed
            if !tail.isEmpty { results.append(tail) }
        }
        return results
    }

    /// Structural paragraph splitter: cleanly distinguishes headings, cohesive list blocks
    /// (including nested/indented sub-bullets & continuation lines), fenced code blocks, and prose paragraphs.
    private static func splitParagraphs(_ text: String) -> [String] {
        let rawLines = text.components(separatedBy: "\n")

        func isIndented(_ line: String) -> Bool {
            line.hasPrefix("  ") || line.hasPrefix("\t")
        }

        func isListItem(_ trimmed: String) -> Bool {
            let bulletPrefixes = ["- ", "* ", "+ ", "• ", "· ", "▪ ", "◦ ", "▸ ", "‣ ", "☐ ", "☑ ", "✓ ", "✅ ", "– ", "— "]
            if bulletPrefixes.contains(where: { trimmed.hasPrefix($0) }) { return true }
            if trimmed.range(of: #"^(?:\d{1,3}\.\s+\S|\d{1,3}[、)）]\s*\S|[（(]\d{1,3}[）)]\s*\S|[a-zA-Z][.)]\s+\S|[①-⑳]\s*\S)"#, options: .regularExpression) != nil {
                // Exclude multi-level headings like "1.1 研究背景"
                if trimmed.range(of: #"^\d+\.\d+"#, options: .regularExpression) != nil { return false }
                return true
            }
            return false
        }

        func isExplicitHeading(_ trimmed: String) -> Bool {
            if trimmed.range(of: #"^#{1,6}\s+\S"#, options: .regularExpression) != nil { return true }
            if trimmed.range(of: #"^第[一二三四五六七八九十百千万0-9]+[章节部分节条讲篇回幕](?:\s|$|：|:)"#, options: .regularExpression) != nil { return true }
            let endPunct: Set<Character> = ["。", "！", "？", ".", "!", "?"]
            let endsWithSentencePunct = trimmed.last.map { endPunct.contains($0) } ?? false
            if !endsWithSentencePunct && trimmed.count <= 45 {
                if trimmed.range(of: #"^[一二三四五六七八九十]{1,3}[、.．]\s*\S"#, options: .regularExpression) != nil { return true }
                if trimmed.range(of: #"^[（(][一二三四五六七八九十]{1,3}[）)]\s*\S"#, options: .regularExpression) != nil { return true }
                if trimmed.range(of: #"^\d+(?:\.\d+)+(?:\s+\S|[\u{4E00}-\u{9FFF}])"#, options: .regularExpression) != nil { return true }
            }
            return false
        }

        func isSetextUnderline(_ trimmed: String) -> Bool {
            trimmed.range(of: #"^(?:={3,}|-{3,})$"#, options: .regularExpression) != nil
        }

        func hasProsePunctuation(_ s: String) -> Bool {
            s.contains { "。！？，；.!?,;".contains($0) }
        }

        func isContextualTitle(at index: Int) -> Bool {
            let line = rawLines[index]
            let trimmed = line.trimmed
            guard !trimmed.isEmpty, !isIndented(line), !isListItem(trimmed),
                  (2...36).contains(trimmed.count) else { return false }
            let forbiddenEnd: Set<Character> = ["。", "！", "？", ".", "!", "?", ",", "，", ";", "；", ":", "："]
            if let last = trimmed.last, forbiddenEnd.contains(last) { return false }
            guard index + 1 < rawLines.count else { return false }
            let nextTrimmed = rawLines[index + 1].trimmed
            guard !nextTrimmed.isEmpty else { return false }
            if isSetextUnderline(nextTrimmed) { return true }

            let prevTrimmed = index > 0 ? rawLines[index - 1].trimmed : ""
            let prevIsBoundary = index == 0 || prevTrimmed.isEmpty || isExplicitHeading(prevTrimmed)
            let prevEndsSentence = prevTrimmed.last.map { "。！？.!?".contains($0) } ?? false
            let validBoundary = prevIsBoundary || (prevEndsSentence && !hasProsePunctuation(trimmed) && (3...24).contains(trimmed.count))
            guard validBoundary else { return false }

            // Must be followed by real body prose (with punctuation or notably longer) or a list
            return isListItem(nextTrimmed) || hasProsePunctuation(nextTrimmed) || nextTrimmed.count >= max(20, trimmed.count * 2)
        }

        enum BlockKind { case none, prose, list, codeFence }
        var blocks: [String] = []
        var current: [String] = []
        var kind: BlockKind = .none

        func flush() {
            let joined = current.joined(separator: "\n").trimmed
            if !joined.isEmpty { blocks.append(joined) }
            current.removeAll()
            kind = .none
        }

        var index = 0
        while index < rawLines.count {
            let line = rawLines[index]
            let trimmed = line.trimmed

            // Preserve Markdown fenced code blocks intact
            if trimmed.hasPrefix("```") {
                if kind == .codeFence {
                    current.append(line)
                    flush()
                } else {
                    flush()
                    kind = .codeFence
                    current.append(line)
                }
                index += 1
                continue
            }
            if kind == .codeFence {
                current.append(line)
                index += 1
                continue
            }

            if trimmed.isEmpty {
                // If inside a list and the next non-blank line is an indented continuation/sub-item, keep it grouped
                if kind == .list {
                    let nextNonBlank = rawLines[(index + 1)...].first { !$0.trimmed.isEmpty }
                    if let next = nextNonBlank, isIndented(next) {
                        current.append("")
                        index += 1
                        continue
                    }
                }
                flush()
                index += 1
                continue
            }

            // Explicit or contextual heading -> always its own distinct block
            if isExplicitHeading(trimmed) || isContextualTitle(at: index) {
                flush()
                blocks.append(trimmed)
                if index + 1 < rawLines.count && isSetextUnderline(rawLines[index + 1].trimmed) {
                    index += 2
                } else {
                    index += 1
                }
                continue
            }

            let listLine = isListItem(trimmed)
            if listLine {
                if kind != .list {
                    flush()
                    kind = .list
                }
                current.append(line)
            } else if kind == .list && isIndented(line) {
                // Indented wrapped continuation line belonging to the current list item
                current.append(line)
            } else {
                if kind == .list {
                    flush()
                }
                kind = .prose
                current.append(trimmed)
            }
            index += 1
        }
        flush()
        return blocks
    }

    private static func splitSentences(_ text: String) -> [String] {
        let cjkEnders: Set<Character> = ["。", "！", "？"]
        let asciiEnders: Set<Character> = [".", "!", "?"]
        let closingWrappers: Set<Character> = ["”", "’", "」", "』", "》", "）", "】", ")", "]", "\"", "'"]
        let abbreviations: Set<String> = [
            "mr", "mrs", "ms", "dr", "prof", "sr", "jr", "vs", "etc", "fig", "eq", "no", "al",
            "vol", "ch", "inc", "ltd", "st", "jan", "feb", "mar", "apr", "aug", "sep", "sept",
            "oct", "nov", "dec", "e.g", "i.e", "u.s", "u.k"
        ]

        func isCJK(_ ch: Character?) -> Bool {
            guard let scalar = ch?.unicodeScalars.first else { return false }
            let v = scalar.value
            return (0x4E00...0x9FFF).contains(v) || (0x3400...0x4DBF).contains(v)
                || (0x3000...0x303F).contains(v) || (0xFF00...0xFFEF).contains(v)
        }

        func wordBefore(_ chars: [Character], index: Int) -> String {
            var j = index - 1
            while j >= 0 && (chars[j].isLetter || chars[j] == ".") { j -= 1 }
            guard j + 1 < index else { return "" }
            return String(chars[(j + 1)..<index]).lowercased()
        }

        var results: [String] = []
        // Process each non-empty line independently so headings / bullet items also stay cleanly separated.
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = String(rawLine).trimmed
            guard !line.isEmpty else { continue }
            let chars = Array(line)
            var start = 0
            var i = 0
            while i < chars.count {
                let ch = chars[i]
                var isBoundary = false

                if cjkEnders.contains(ch) {
                    isBoundary = true
                } else if asciiEnders.contains(ch) {
                    let prev: Character? = i > 0 ? chars[i - 1] : nil
                    let next: Character? = i + 1 < chars.count ? chars[i + 1] : nil
                    if ch == "." {
                        // Skip ellipsis (...), decimals (3.14), versions (v2.0), domains/paths (apple.com)
                        let isEllipsis = prev == "." || next == "."
                        let isDecimal = prev?.isNumber == true && next?.isNumber == true
                        // Look ahead past optional closing wrappers to verify sentence boundary
                        var look = i + 1
                        while look < chars.count && closingWrappers.contains(chars[look]) { look += 1 }
                        let afterWrapper: Character? = look < chars.count ? chars[look] : nil
                        let validAfter = afterWrapper == nil || afterWrapper!.isWhitespace || isCJK(afterWrapper)
                        let tokenBefore = wordBefore(chars, index: i)
                        let isAbbrev = abbreviations.contains(tokenBefore)
                        if !isEllipsis && !isDecimal && validAfter && !isAbbrev {
                            isBoundary = true
                        }
                    } else {
                        // ASCII '!' or '?': skip query strings like ?id=1 by checking what follows wrappers
                        var look = i + 1
                        while look < chars.count && (asciiEnders.contains(chars[look]) || cjkEnders.contains(chars[look]) || closingWrappers.contains(chars[look])) {
                            look += 1
                        }
                        let after: Character? = look < chars.count ? chars[look] : nil
                        if after == nil || after!.isWhitespace || isCJK(after) {
                            isBoundary = true
                        }
                    }
                }

                if isBoundary {
                    var end = i + 1
                    // Consume stacked terminators (e.g. "？！", "!!")
                    while end < chars.count && (cjkEnders.contains(chars[end]) || asciiEnders.contains(chars[end])) {
                        end += 1
                    }
                    // Keep immediately following closing quotes/brackets attached to this sentence
                    while end < chars.count && closingWrappers.contains(chars[end]) {
                        end += 1
                    }
                    let piece = String(chars[start..<end]).trimmed
                    if !piece.isEmpty { results.append(piece) }
                    i = end
                    while i < chars.count && chars[i].isWhitespace { i += 1 }
                    start = i
                } else {
                    i += 1
                }
            }
            if start < chars.count {
                let tail = String(chars[start..<chars.count]).trimmed
                if !tail.isEmpty { results.append(tail) }
            }
        }
        return results
    }
}

enum PasteTextStyle: String, Codable, CaseIterable, Identifiable {
    case plain, formatted
    var id: Self { self }
    var title: String { self == .plain ? L("pasteStyle.plain") : L("pasteStyle.formatted") }
}

enum PetActivity: String, CaseIterable, Codable {
    case blink = "Blink", tea = "Tea", music = "Music", work = "Work", read = "Read"

    var title: String {
        switch self {
        case .blink: return L("pet.activity.blink")
        case .tea: return L("pet.activity.tea")
        case .music: return L("pet.activity.music")
        case .work: return L("pet.activity.work")
        case .read: return L("pet.activity.read")
        }
    }
}

enum PetAction {
    case write(Int), discard, recover
}

enum TrashReason: String, Codable, Equatable {
    case popped, deleted

    var title: String { self == .deleted ? L("trash.origin.deleted") : L("trash.origin.popped") }
}

enum TrashAutoEmptyPolicy: String, Codable, CaseIterable, Identifiable {
    case never, oneDay, sevenDays, thirtyDays

    var id: Self { self }

    var title: String {
        switch self {
        case .never: return L("trash.autoEmpty.never")
        case .oneDay: return L("trash.autoEmpty.1d")
        case .sevenDays: return L("trash.autoEmpty.7d")
        case .thirtyDays: return L("trash.autoEmpty.30d")
        }
    }

    var shortTitle: String {
        switch self {
        case .never: return L("trash.autoEmpty.never.short")
        case .oneDay: return L("trash.autoEmpty.1d.short")
        case .sevenDays: return L("trash.autoEmpty.7d.short")
        case .thirtyDays: return L("trash.autoEmpty.30d.short")
        }
    }

    var retentionInterval: TimeInterval? {
        switch self {
        case .never: return nil
        case .oneDay: return 24 * 3600
        case .sevenDays: return 7 * 24 * 3600
        case .thirtyDays: return 30 * 24 * 3600
        }
    }

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: raw) ?? .never
    }
}

struct DiscardedNote: Codable, Identifiable, Equatable {
    let id: UUID
    let discardedAt: Date
    let byteCount: Int
    var reason: TrashReason

    init(id: UUID, discardedAt: Date = .now, byteCount: Int, reason: TrashReason = .popped) {
        self.id = id
        self.discardedAt = discardedAt
        self.byteCount = byteCount
        self.reason = reason
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        id = try box.decode(UUID.self, forKey: .id)
        discardedAt = try box.decode(Date.self, forKey: .discardedAt)
        byteCount = try box.decode(Int.self, forKey: .byteCount)
        reason = try box.decodeIfPresent(TrashReason.self, forKey: .reason) ?? .popped
    }
}

struct WorkspaceData: Codable {
    var mode: PasteMode = .stack
    var stackOrder: StackOrder = .lifo
    var modeSwitchPolicy: ModeSwitchClipboardPolicy = .isolate
    var stackDuplicatePolicy: StackDuplicatePolicy = .incrementUses
    var autoReturnToClassicWhenEmpty = false
    var splitRule: SplitRule = .off
    var customSplitDelimiters: [String] = [",", "，", "、"]
    var customSplitKeepDelimiter = false
    var trashAutoEmpty: TrashAutoEmptyPolicy = .never
    var pasteTextStyle: PasteTextStyle = .plain
    var history: [Clip] = []
    var stack: [UUID] = []
    var remainingUses: [UUID: Int] = [:]
    var snippets: [Snippet] = []
    var compositions: [Composition] = []
    var trash: [DiscardedNote] = []
    var desktopPet = true

    var splitLines: Bool {
        get { splitRule != .off }
        set { splitRule = newValue ? (splitRule == .off ? .line : splitRule) : .off }
    }

    var customSplitDelimiter: String {
        get { customSplitDelimiters.first ?? "," }
        set { customSplitDelimiters = newValue.isEmpty ? [] : [newValue] }
    }

    static let pasteLimit = 99

    func uses(for id: UUID) -> Int { min(Self.pasteLimit, max(1, remainingUses[id] ?? 1)) }

    mutating func setUses(_ value: Int, for id: UUID) {
        remainingUses[id] = value > 1 ? min(value, Self.pasteLimit) : nil
    }

    mutating func removeFromStack(_ id: UUID) {
        stack.removeAll { $0 == id }
        remainingUses[id] = nil
    }

    enum CodingKeys: String, CodingKey {
        case mode, stackOrder, modeSwitchPolicy, stackDuplicatePolicy, autoReturnToClassicWhenEmpty
        case splitRule, customSplitDelimiters, customSplitKeepDelimiter, customSplitDelimiter, splitLines
        case trashAutoEmpty, pasteTextStyle
        case history, stack, remainingUses, snippets, compositions, trash, desktopPet
    }

    init() {}

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        mode = try values.decode(PasteMode.self, forKey: .mode)
        stackOrder = try values.decodeIfPresent(StackOrder.self, forKey: .stackOrder) ?? .lifo
        modeSwitchPolicy = try values.decodeIfPresent(ModeSwitchClipboardPolicy.self, forKey: .modeSwitchPolicy) ?? .isolate
        stackDuplicatePolicy = try values.decodeIfPresent(StackDuplicatePolicy.self, forKey: .stackDuplicatePolicy) ?? .incrementUses
        autoReturnToClassicWhenEmpty = try values.decodeIfPresent(Bool.self, forKey: .autoReturnToClassicWhenEmpty) ?? false
        if let decodedRule = try values.decodeIfPresent(SplitRule.self, forKey: .splitRule) {
            splitRule = decodedRule
        } else {
            let legacySplit = try values.decodeIfPresent(Bool.self, forKey: .splitLines) ?? false
            splitRule = legacySplit ? .line : .off
        }
        if let decodedDelims = try values.decodeIfPresent([String].self, forKey: .customSplitDelimiters) {
            customSplitDelimiters = decodedDelims
        } else if let legacyDelim = try values.decodeIfPresent(String.self, forKey: .customSplitDelimiter), !legacyDelim.isEmpty {
            customSplitDelimiters = [legacyDelim]
        } else {
            customSplitDelimiters = [",", "，", "、"]
        }
        customSplitKeepDelimiter = try values.decodeIfPresent(Bool.self, forKey: .customSplitKeepDelimiter) ?? false
        trashAutoEmpty = try values.decodeIfPresent(TrashAutoEmptyPolicy.self, forKey: .trashAutoEmpty) ?? .never
        pasteTextStyle = try values.decodeIfPresent(PasteTextStyle.self, forKey: .pasteTextStyle) ?? .plain
        history = try values.decode([Clip].self, forKey: .history)
        stack = try values.decode([UUID].self, forKey: .stack)
        remainingUses = try values.decodeIfPresent([UUID: Int].self, forKey: .remainingUses) ?? [:]
        snippets = try values.decode([Snippet].self, forKey: .snippets)
        compositions = try values.decode([Composition].self, forKey: .compositions)
        trash = try values.decodeIfPresent([DiscardedNote].self, forKey: .trash) ?? []
        desktopPet = try values.decodeIfPresent(Bool.self, forKey: .desktopPet) ?? true
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(mode, forKey: .mode)
        try container.encode(stackOrder, forKey: .stackOrder)
        try container.encode(modeSwitchPolicy, forKey: .modeSwitchPolicy)
        try container.encode(stackDuplicatePolicy, forKey: .stackDuplicatePolicy)
        try container.encode(autoReturnToClassicWhenEmpty, forKey: .autoReturnToClassicWhenEmpty)
        try container.encode(splitRule, forKey: .splitRule)
        try container.encode(customSplitDelimiters, forKey: .customSplitDelimiters)
        try container.encode(customSplitKeepDelimiter, forKey: .customSplitKeepDelimiter)
        try container.encode(customSplitDelimiter, forKey: .customSplitDelimiter)
        try container.encode(splitLines, forKey: .splitLines)
        try container.encode(trashAutoEmpty, forKey: .trashAutoEmpty)
        try container.encode(pasteTextStyle, forKey: .pasteTextStyle)
        try container.encode(history, forKey: .history)
        try container.encode(stack, forKey: .stack)
        try container.encode(remainingUses, forKey: .remainingUses)
        try container.encode(snippets, forKey: .snippets)
        try container.encode(compositions, forKey: .compositions)
        try container.encode(trash, forKey: .trash)
        try container.encode(desktopPet, forKey: .desktopPet)
    }
}
