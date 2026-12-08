import AppKit
import SwiftUI

enum ClipDetail {
    case web(URL, rawText: String)
    case text(String, isCode: Bool, colorSwatch: NSColor?)
    case image(NSImage, pixelSize: CGSize?)
    case files([URL])
    case sensitive(masked: String, raw: String, kind: ClipboardKind)
    case unavailable
}

struct ScrollTarget: Equatable {
    let id: UUID
    let direction: Int
    let token = UUID()
}

struct RowClickTracker {
    private var lastID: UUID?
    private var lastTimestamp: TimeInterval = 0

    /// Records a click on `id` with 0ms delay.
    /// Returns `true` when this click completes a double-click on the same item within `interval`.
    mutating func registerClick(on id: UUID, now: TimeInterval = ProcessInfo.processInfo.systemUptime,
                                interval: TimeInterval = NSEvent.doubleClickInterval) -> Bool {
        if lastID == id && (now - lastTimestamp) <= max(0.2, interval) {
            lastID = nil
            lastTimestamp = 0
            return true
        }
        lastID = id
        lastTimestamp = now
        return false
    }

    mutating func reset() {
        lastID = nil
        lastTimestamp = 0
    }
}

enum DeleteScope: Equatable {
    case none, stack, history, trash
}

@MainActor
final class HistoryInteraction: ObservableObject {
    private(set) var visible: [UUID] = []
    private(set) var fullyVisible: Set<UUID> = []
    private(set) var items: [UUID] = []
    private(set) var activeViewportID: UUID?
    private(set) var anchorID: UUID?
    var deleteScope: DeleteScope = .none
    private var clickTracker = RowClickTracker()
    @Published var commandDown = false
    @Published var selected: Clip?
    @Published var selectedIDs: Set<UUID> = []
    @Published var preview: Clip?
    @Published var scrollTarget: ScrollTarget?
    @Published private(set) var navigationTick = 0
    let coordinateSpace = UUID()

    func attachViewport(_ viewportID: UUID, items: [UUID], deleteScope: DeleteScope = .none) {
        activeViewportID = viewportID
        self.items = items
        self.deleteScope = deleteScope
    }

    func setItems(_ next: [UUID], viewportID: UUID? = nil, deleteScope: DeleteScope? = nil) {
        if let viewportID {
            if activeViewportID == nil { activeViewportID = viewportID }
            guard activeViewportID == viewportID else { return }
        }
        if let deleteScope { self.deleteScope = deleteScope }
        if items != next {
            items = next
            let valid = Set(next)
            let pruned = selectedIDs.intersection(valid)
            if pruned != selectedIDs { selectedIDs = pruned }
            if let sel = selected, !valid.contains(sel.id) { selected = nil }
            if let anc = anchorID, !valid.contains(anc) { anchorID = nil }
        }
    }

    func detachViewport(_ viewportID: UUID) {
        guard activeViewportID == viewportID else { return }
        activeViewportID = nil
        deleteScope = .none
        items = []
        visible = []
        fullyVisible = []
    }

    func sync(frames: [UUID: CGRect], viewportHeight: CGFloat, items: [UUID], viewportID: UUID, deleteScope: DeleteScope? = nil) {
        if activeViewportID == nil { activeViewportID = viewportID }
        guard activeViewportID == viewportID else { return }
        setItems(items, viewportID: viewportID, deleteScope: deleteScope)
        update(frames, viewportHeight: viewportHeight, viewportID: viewportID)
    }

    func update(_ frames: [UUID: CGRect], viewportHeight: CGFloat, viewportID: UUID? = nil) {
        if let viewportID {
            if activeViewportID == nil { activeViewportID = viewportID }
            guard activeViewportID == viewportID else { return }
        }
        let complete = frames.filter { _, frame in
            frame.height > 0 && frame.minY >= -0.5 && frame.maxY <= viewportHeight + 0.5
        }
        fullyVisible = Set(complete.keys)
        let next = Self.visibleRows(frames, viewportHeight: viewportHeight)
        guard visible != next else { return }
        if commandDown { objectWillChange.send() }
        visible = next
    }

    static func visibleRows(_ frames: [UUID: CGRect], viewportHeight: CGFloat) -> [UUID] {
        let complete = frames.filter { _, frame in
            frame.height > 0 && frame.minY >= -0.5 && frame.maxY <= viewportHeight + 0.5
        }
        let candidates = complete.isEmpty ? frames.filter { _, frame in
            frame.height > 0 && frame.midY >= 0 && frame.midY < viewportHeight
        } : complete
        return candidates
            .sorted { $0.value.minY < $1.value.minY }
            .prefix(9).map(\.key)
    }

    func number(for id: UUID) -> Int? {
        guard commandDown else { return nil }
        return visible.firstIndex(of: id).map { $0 + 1 }
    }

    func clipID(for event: NSEvent) -> UUID? {
        let modifiers = event.modifierFlags.intersection([.command, .control, .shift, .option])
        guard modifiers == .command, let characters = event.charactersIgnoringModifiers,
              let number = Int(characters), (1...9).contains(number), visible.indices.contains(number - 1) else { return nil }
        return visible[number - 1]
    }

    func isSelected(_ id: UUID) -> Bool {
        selectedIDs.contains(id) || selected?.id == id
    }

    func orderedSelectedIDs() -> [UUID] {
        let list = items.isEmpty ? visible : items
        if !selectedIDs.isEmpty {
            if !list.isEmpty {
                let ordered = list.filter { selectedIDs.contains($0) }
                if !ordered.isEmpty { return ordered }
            }
            return Array(selectedIDs)
        }
        return selected.map { [$0.id] } ?? []
    }

    func nextSelectionID(afterRemoving removed: Set<UUID>) -> UUID? {
        let list = items.isEmpty ? visible : items
        guard !list.isEmpty else { return nil }
        let firstRemoved = list.firstIndex { removed.contains($0) } ?? 0
        if let after = list[firstRemoved...].first(where: { !removed.contains($0) }) {
            return after
        }
        return list[..<firstRemoved].last(where: { !removed.contains($0) })
    }

    func select(_ clip: Clip) {
        selected = clip
        selectedIDs = [clip.id]
        anchorID = clip.id
        if preview != nil { preview = clip }
    }

    func selectAll(resolve: (UUID) -> Clip?) {
        let list = items.isEmpty ? visible : items
        guard !list.isEmpty else { return }
        clickTracker.reset()
        selectedIDs = Set(list)
        if selected == nil || !selectedIDs.contains(selected!.id), let first = resolve(list[0]) {
            selected = first
        }
        if anchorID == nil { anchorID = list.first }
    }

    /// Selects `clip` immediately (0ms latency) and supports Shift range selection and Cmd toggle selection.
    /// Returns `true` only when a plain unmodified click completes a double-click.
    @discardableResult
    func handleTap(on clip: Clip,
                   modifiers: NSEvent.ModifierFlags = [],
                   resolve: ((UUID) -> Clip?)? = nil,
                   now: TimeInterval = ProcessInfo.processInfo.systemUptime,
                   interval: TimeInterval = NSEvent.doubleClickInterval) -> Bool {
        let flags = modifiers.intersection([.shift, .command])
        let list = items.isEmpty ? visible : items

        if flags.contains(.shift) {
            clickTracker.reset()
            let anchor = anchorID ?? selected?.id
            if let anchor, let start = list.firstIndex(of: anchor), let end = list.firstIndex(of: clip.id) {
                let rangeIDs = Set(list[min(start, end)...max(start, end)])
                if flags.contains(.command) {
                    selectedIDs.formUnion(rangeIDs)
                } else {
                    selectedIDs = rangeIDs
                }
            } else {
                selectedIDs.insert(clip.id)
                anchorID = clip.id
            }
            selected = clip
            if preview != nil { preview = clip }
            return false
        }

        if flags.contains(.command) {
            clickTracker.reset()
            if selectedIDs.contains(clip.id) {
                selectedIDs.remove(clip.id)
                if selected?.id == clip.id {
                    let fallbackID = list.first { selectedIDs.contains($0) } ?? selectedIDs.first
                    selected = fallbackID.flatMap { resolve?($0) }
                }
            } else {
                selectedIDs.insert(clip.id)
                selected = clip
                anchorID = clip.id
            }
            if preview != nil, let sel = selected { preview = sel }
            return false
        }

        select(clip)
        return clickTracker.registerClick(on: clip.id, now: now, interval: interval)
    }

    @discardableResult
    func navigate(by offset: Int, extendSelection: Bool = false, resolve: (UUID) -> Clip?) -> Bool {
        let list = items.isEmpty ? visible : items
        guard !list.isEmpty else { return false }
        let current = selected.flatMap { list.firstIndex(of: $0.id) }
        let index = current.map { min(list.count - 1, max(0, $0 + offset)) }
            ?? (offset > 0 ? 0 : list.count - 1)
        let nextID = list[index]
        guard let clip = resolve(nextID) else { return false }
        clickTracker.reset()
        if extendSelection {
            let anchor = anchorID ?? selected?.id ?? nextID
            anchorID = anchor
            if let a = list.firstIndex(of: anchor), let b = list.firstIndex(of: nextID) {
                selectedIDs = Set(list[min(a, b)...max(a, b)])
            } else {
                selectedIDs.insert(nextID)
            }
            selected = clip
            if preview != nil { preview = clip }
        } else {
            select(clip)
        }
        navigationTick += 1
        if !fullyVisible.contains(nextID) {
            scrollTarget = ScrollTarget(id: nextID, direction: offset)
        }
        return true
    }

    func resetSelection() {
        selected = nil
        selectedIDs = []
        anchorID = nil
        preview = nil
        scrollTarget = nil
        clickTracker.reset()
    }

    func reset() {
        commandDown = false
        activeViewportID = nil
        deleteScope = .none
        visible = []
        fullyVisible = []
        items = []
        selected = nil
        selectedIDs = []
        anchorID = nil
        preview = nil
        scrollTarget = nil
        clickTracker.reset()
    }
}

private struct HistoryFrames: PreferenceKey {
    static let defaultValue: [UUID: CGRect] = [:]

    static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

struct HistoryViewport<Content: View>: View {
    @ObservedObject var interaction: HistoryInteraction
    var items: [UUID] = []
    var deleteScope: DeleteScope = .none
    @ViewBuilder var content: () -> Content
    @ViewState private var viewportID = UUID()

    var body: some View {
        GeometryReader { viewport in
            ScrollViewReader { proxy in
                ScrollView { content() }
                    .coordinateSpace(name: interaction.coordinateSpace)
                    .onPreferenceChange(HistoryFrames.self) {
                        interaction.sync(frames: $0, viewportHeight: viewport.size.height,
                                         items: items, viewportID: viewportID, deleteScope: deleteScope)
                    }
                    .onAppear { interaction.attachViewport(viewportID, items: items, deleteScope: deleteScope) }
                    .onChange(of: items) { interaction.setItems($0, viewportID: viewportID, deleteScope: deleteScope) }
                    .onChange(of: deleteScope) { interaction.setItems(items, viewportID: viewportID, deleteScope: $0) }
                    .onChange(of: interaction.scrollTarget) { target in
                        guard let target else { return }
                        withAnimation(.easeOut(duration: 0.14)) {
                            proxy.scrollTo(target.id, anchor: target.direction > 0 ? .bottom : .top)
                        }
                    }
                    .onDisappear {
                        interaction.detachViewport(viewportID)
                    }
            }
        }
    }
}

extension View {
    func historyRowFrame(_ id: UUID, in interaction: HistoryInteraction) -> some View {
        background {
            GeometryReader { row in
                Color.clear.preference(key: HistoryFrames.self, value: [id: row.frame(in: .named(interaction.coordinateSpace))])
            }
        }
    }
}

struct ShortcutBadge: View {
    let number: Int
    @Environment(\.woolAccent) private var accent

    var body: some View {
        Text("⌘\(number)")
            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
            .foregroundStyle(accent.primary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2.5)
            .background(accent.wash, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(accent.border, lineWidth: 0.75))
            .accessibilityLabel(L("a11y.cmdNumberPaste", number))
    }
}
