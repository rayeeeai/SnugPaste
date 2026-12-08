import Foundation

enum AppLanguage: String, CaseIterable, Codable, Identifiable {
    case system
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case en
    case ja
    case ko

    var id: String { rawValue }

    /// Each concrete language renders in its own native script so users can always find their language.
    var title: String {
        switch self {
        case .system: return L("lang.system")
        case .zhHans: return "简体中文"
        case .zhHant: return "繁體中文"
        case .en: return "English"
        case .ja: return "日本語"
        case .ko: return "한국어"
        }
    }

    static let supportedCodes: [String] = ["zh-Hans", "zh-Hant", "en", "ja", "ko"]

    var resolvedCode: String {
        if self != .system { return rawValue }
        return Self.resolvePreferredCode(Locale.preferredLanguages)
    }

    static func resolvePreferredCode(_ preferred: [String]) -> String {
        for raw in preferred {
            let lower = raw.lowercased()
            if lower.hasPrefix("zh-hant") || lower.hasPrefix("zh-tw") || lower.hasPrefix("zh-hk") || lower.hasPrefix("zh-mo") {
                return "zh-Hant"
            }
            if lower.hasPrefix("zh") { return "zh-Hans" }
            if lower.hasPrefix("ja") { return "ja" }
            if lower.hasPrefix("ko") { return "ko" }
            if lower.hasPrefix("en") { return "en" }
        }
        return "zh-Hans"
    }

    var locale: Locale {
        Locale(identifier: resolvedCode)
    }

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: raw) ?? .system
    }
}

final class AppLocalization: @unchecked Sendable {
    static let shared = AppLocalization()

    private let lock = NSLock()
    private var language: AppLanguage = .system
    private var bundleCache: [String: Bundle] = [:]
    private let missingSentinel = "__SNUGPASTE_MISSING_KEY__"

    private init() {}

    var currentLanguage: AppLanguage {
        lock.lock()
        defer { lock.unlock() }
        return language
    }

    var currentCode: String {
        lock.lock()
        let lang = language
        lock.unlock()
        return lang.resolvedCode
    }

    var locale: Locale {
        Locale(identifier: currentCode)
    }

    func setLanguage(_ newLanguage: AppLanguage) {
        lock.lock()
        language = newLanguage
        lock.unlock()
    }

    func string(_ key: String) -> String {
        let code = currentCode
        if let active = bundle(for: code) {
            let value = active.localizedString(forKey: key, value: missingSentinel, table: "Localizable")
            if value != missingSentinel { return value }
        }
        if code != "zh-Hans", let fallback = bundle(for: "zh-Hans") {
            let value = fallback.localizedString(forKey: key, value: missingSentinel, table: "Localizable")
            if value != missingSentinel { return value }
        }
        return key
    }

    func format(_ key: String, _ args: [CVarArg]) -> String {
        let template = string(key)
        return String(format: template, locale: locale, arguments: args)
    }

    func bundle(for code: String) -> Bundle? {
        lock.lock()
        if let cached = bundleCache[code] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        let loaded = locateBundle(for: code)
        if let loaded {
            lock.lock()
            bundleCache[code] = loaded
            lock.unlock()
        }
        return loaded
    }

    private func locateBundle(for code: String) -> Bundle? {
        if let path = Bundle.main.path(forResource: code, ofType: "lproj"),
           let b = Bundle(path: path) {
            return b
        }
        // Fallback for `swift run` during local development outside an .app bundle
        let devPaths = [
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent("Packaging/Localization/\(code).lproj"),
            Bundle.main.bundleURL.deletingLastPathComponent()
                .appendingPathComponent("Packaging/Localization/\(code).lproj")
        ]
        for url in devPaths {
            if let b = Bundle(url: url) { return b }
        }
        return nil
    }

    func stringsDictionary(for code: String, table: String = "Localizable") -> [String: String]? {
        guard let b = bundle(for: code),
              let url = b.url(forResource: table, withExtension: "strings"),
              let dict = NSDictionary(contentsOf: url) as? [String: String] else {
            return nil
        }
        return dict
    }
}

func L(_ key: String) -> String {
    AppLocalization.shared.string(key)
}

func L(_ key: String, _ args: CVarArg...) -> String {
    AppLocalization.shared.format(key, args)
}
