import AppKit
import UniformTypeIdentifiers

struct StackPasteArchive: Codable {
    static let identifier = "com.stackpaste.backup"
    var format = Self.identifier
    var version = 1
    var exportedAt = Date()
    let workspace: WorkspaceData
    let payloads: [UUID: ClipboardPayload]

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }
}

enum ClipboardArchive {
    case stackPaste(StackPasteArchive)
    case pasteNow([(Clip, ClipboardPayload)], skipped: Int)

    enum Error: LocalizedError {
        case unsupported, inconsistent, unavailable
        var errorDescription: String? {
            switch self {
            case .unsupported: return L("archive.error.unsupported")
            case .inconsistent: return L("archive.error.inconsistent")
            case .unavailable: return L("archive.error.unavailable")
            }
        }
    }

    static func decode(_ bytes: Data) throws -> Self {
        let decoder = JSONDecoder()
        struct Header: Decodable { let format: String? }
        if let header = try? decoder.decode(Header.self, from: bytes), let format = header.format {
            guard format == StackPasteArchive.identifier else { throw Error.unsupported }
            let archive = try decoder.decode(StackPasteArchive.self, from: bytes)
            guard archive.version == 1 else { throw Error.unsupported }
            let state = archive.workspace
            let ids = Set(state.history.map(\.id))
            guard ids.count == state.history.count, Set(state.stack).count == state.stack.count,
                  Set(state.trash.map(\.id)).count == state.trash.count,
                  Set(state.snippets.map(\.id)).count == state.snippets.count,
                  Set(state.compositions.map(\.id)).count == state.compositions.count,
                  ids == Set(archive.payloads.keys),
                  archive.payloads.values.allSatisfy({ !$0.items.isEmpty && $0.items.allSatisfy { !$0.isEmpty } }),
                  Set(state.stack).isSubset(of: ids), Set(state.trash.map(\.id)).isSubset(of: ids),
                  Set(state.stack).isDisjoint(with: state.trash.map(\.id)) else { throw Error.inconsistent }
            return .stackPaste(archive)
        }

        guard let external = try? decoder.decode(PasteNowFile.self, from: bytes) else { throw Error.unsupported }
        let appNames = Dictionary(external.applications.map { ($0.bundleID, $0.name) }, uniquingKeysWith: { first, _ in first })
        let entries: [(Clip, ClipboardPayload)] = external.items.compactMap { item in
            guard let payload = item.payload() else { return nil }
            let bundle = item.appBundleID?.trimmed
            let source = bundle.map { appNames[$0] ?? $0 } ?? "PasteNow"
            let stamp = item.timestamp ?? Date().timeIntervalSinceReferenceDate
            guard stamp.isFinite else { return nil }
            let date = stamp > 1_200_000_000 ? Date(timeIntervalSince1970: stamp) : Date(timeIntervalSinceReferenceDate: stamp)
            let clip = Clip(payload: payload, source: source, bundle: bundle, date: date)
            return (clip, payload)
        }
        return .pasteNow(entries.sorted { $0.0.date > $1.0.date }, skipped: external.items.count - entries.count)
    }
}

private struct PasteNowFile: Decodable {
    let items: [Item]
    let applications: [App]

    struct App: Decodable {
        let bundleID: String
        let name: String
    }

    enum CodingKeys: String, CodingKey { case items, applications }
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        items = try container.decode([Item].self, forKey: .items)
        applications = (try? container.decode([App].self, forKey: .applications)) ?? []
    }

    struct Item: Decodable {
        let appBundleID: String?
        let text: String?
        let timestamp: Double?
        let baseUniformType: String?
        let rtfData: Data?
        let urlData: Data?
        let fileUrlData: Data?
        let pasteItemDataStructArray: [ClipboardPayload.Representation]?

        func payload() -> ClipboardPayload? {
            let standard = Set([NSPasteboard.PasteboardType.string, .rtf, .html, .URL, .fileURL, .pdf, .tiff, .png].map(\.rawValue))
            var items: [[ClipboardPayload.Representation]] = [[]]
            for part in pasteItemDataStructArray ?? [] {
                guard !part.data.isEmpty, standard.contains(part.type) || UTType(part.type)?.conforms(to: .image) == true else { continue }
                if items[items.count - 1].contains(where: { $0.type == part.type }) { items.append([]) }
                items[items.count - 1].append(part)
            }
            func add(_ type: NSPasteboard.PasteboardType, _ data: Data?) {
                guard let data, !data.isEmpty, !items.joined().contains(where: { $0.type == type.rawValue }) else { return }
                items[0].append(.init(type: type.rawValue, data: data))
            }
            let explicitLink = urlData.flatMap { String(data: $0, encoding: .utf8) }.flatMap(ClipboardPayload.address)
            let explicitFile = fileUrlData.flatMap { String(data: $0, encoding: .utf8) }.flatMap(ClipboardPayload.address)
            if let url = explicitLink, !url.isFileURL { add(.URL, Data(url.absoluteString.utf8)) }
            if let url = explicitFile, url.isFileURL { add(.fileURL, Data(url.absoluteString.utf8)) }
            add(.rtf, rtfData)
            if baseUniformType != NSPasteboard.PasteboardType.fileURL.rawValue || items[0].isEmpty,
               let text, !text.isEmpty { add(.string, Data(text.utf8)) }
            let populated = items.filter { !$0.isEmpty }
            return populated.isEmpty ? nil : ClipboardPayload(items: populated)
        }
    }
}

enum ArchiveAction { case importFile, exportFile }
