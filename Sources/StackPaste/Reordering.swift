import AppKit
import SwiftUI
import UniformTypeIdentifiers

private let reorderType = UTType(exportedAs: "com.stackpaste.mac.reorder", conformingTo: .data)

struct RowReorder: Codable {
    let list: UUID
    let item: UUID

    static func move(_ item: UUID, onto target: UUID, in order: [UUID]) -> [UUID] {
        guard item != target, let old = order.firstIndex(of: item), let new = order.firstIndex(of: target) else { return order }
        var updated = order
        updated.remove(at: old)
        updated.insert(item, at: new)
        return updated
    }

    func provider() -> NSItemProvider {
        let provider = NSItemProvider()
        let bytes = try? JSONEncoder().encode(self)
        provider.registerDataRepresentation(forTypeIdentifier: reorderType.identifier, visibility: .ownProcess) { completion in
            completion(bytes, nil)
            return nil
        }
        return provider
    }
}

struct ReorderHandle: View {
    let payload: RowReorder
    let label: String

    var body: some View {
        Image(systemName: "line.3.horizontal")
            .font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.quiet)
            .frame(width: 24, height: 28).contentShape(Rectangle())
            .onDrag { payload.provider() } preview: {
                Label(label, systemImage: "line.3.horizontal")
                    .font(.system(size: 12)).lineLimit(1)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Color.surface, in: RoundedRectangle(cornerRadius: 8))
            }
            .help(L("reorder.help"))
            .accessibilityLabel(L("reorder.a11y", label))
    }
}

struct ReorderDestination: ViewModifier {
    let list: UUID
    let target: UUID
    let place: (UUID, UUID) -> Void
    @ViewState private var targeted = false
    @Environment(\.woolAccent) private var accent

    func body(content: Content) -> some View {
        content
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(targeted ? accent.primary : .clear, lineWidth: 2).allowsHitTesting(false))
            .onDrop(of: [reorderType], isTargeted: $targeted) { providers in
                guard let provider = providers.first else { return false }
                provider.loadDataRepresentation(forTypeIdentifier: reorderType.identifier) { bytes, _ in
                    guard let bytes, let payload = try? JSONDecoder().decode(RowReorder.self, from: bytes), payload.list == list else { return }
                    DispatchQueue.main.async { place(payload.item, target) }
                }
                return true
            }
    }
}
