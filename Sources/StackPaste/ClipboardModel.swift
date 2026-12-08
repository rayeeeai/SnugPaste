import AppKit
import ApplicationServices
import Combine

enum PasteDecision: Equatable {
    case system, prepared, blocked
}

enum ClipboardFeedback: Equatable {
    case copy, paste
}

struct HUDNotice: Equatable {
    let id = UUID()
    let icon: String
    let mode: PasteMode?
    let title: String
    let subtitle: String?
}

@MainActor
final class ClipboardModel: ObservableObject {
    @Published private(set) var data = WorkspaceData()
    @Published private(set) var tapReady = false
    @Published private(set) var keyboardStatus = KeyboardStatus()
    @Published private(set) var currentClip: Clip?
    @Published private(set) var petScale: Double
    @Published private(set) var displayPreferences: DisplayPreferences
    @Published private(set) var clipboardDenied = false
    @Published private(set) var vaultAvailable = false
    @Published var message: String?

    static let trashCountLimit = 30
    static let trashByteLimit = 32 * 1024 * 1024
    let petActions = PassthroughSubject<PetAction, Never>()
    let clipboardFeedback = PassthroughSubject<ClipboardFeedback, Never>()
    let hudNotices = PassthroughSubject<HUDNotice, Never>()
    let board: NSPasteboard
    let preview: Bool
    let localDevice: String
    private var storage: ClipStorage?
    private var observedCount: Int
    private var latestPayload: ClipboardPayload?
    private var classicPayload: ClipboardPayload?
    private var classicClip: Clip?
    private var bypassCurrent = false
    private var overlayCount: Int?
    private var messageWork: DispatchWorkItem?
    private var writePending = false
    private var writeWork: DispatchWorkItem?
    private var autoReturnWork: DispatchWorkItem?
    private var legacyFingerprints: [UUID: String] = [:]
    private var manuallyStagedCount: Int?
    private let thumbnails = NSCache<NSUUID, NSImage>()
    private var completedAddresses: Set<UUID> = []
    private var missingThumbnails: Set<UUID> = []
    private let thumbnailQueue = DispatchQueue(label: "com.stackpaste.mac.thumbnail", qos: .utility)
    private var legacyAddresses: [UUID: URL] = [:]
    private var thumbnailJobs: Set<UUID> = []
    @Published private(set) var thumbnailRevision = 0
    private struct UndoSnapshot {
        let stack: [UUID]
        let remainingUses: [UUID: Int]
        let trash: [DiscardedNote]
        let label: String
    }

    private var undoStack: [UndoSnapshot] = []
    private static let undoLimit = 20
    private var appIcons = NSCache<NSString, NSImage>()

    init(board: NSPasteboard = .general, preview: Bool = false, storage: ClipStorage? = nil) {
        self.board = board
        self.preview = preview
        let savedScale = preview ? 1 : (UserDefaults.standard.object(forKey: "StackPaste.DesktopPetScale") as? Double ?? 1)
        petScale = PetSize.clamp(savedScale)
        let displayData = preview ? nil : UserDefaults.standard.data(forKey: "StackPaste.DisplayPreferences")
        let loadedDisplay = displayData.flatMap { try? JSONDecoder().decode(DisplayPreferences.self, from: $0) } ?? DisplayPreferences()
        AppLocalization.shared.setLanguage(loadedDisplay.language)
        displayPreferences = loadedDisplay
        localDevice = preview ? L("device.sample") : Host.current().localizedName ?? L("device.thisMac")
        self.storage = storage
        observedCount = board.changeCount
        loadLibrary()
    }

    var stack: [Clip] {
        let entries = Dictionary(uniqueKeysWithValues: data.history.map { ($0.id, $0) })
        return data.stack.reversed().compactMap { entries[$0] }
    }

    var history: [Clip] {
        let deleted = Set(data.trash.filter { $0.reason == .deleted }.map(\.id))
        return data.history.filter { $0.parentCopyID == nil && !deleted.contains($0.id) }
    }

    var trash: [(note: DiscardedNote, clip: Clip)] {
        let entries = Dictionary(uniqueKeysWithValues: data.history.map { ($0.id, $0) })
        return data.trash.reversed().compactMap { note in entries[note.id].map { (note, $0) } }
    }

    var trashBytes: Int { data.trash.reduce(0) { $0 + $1.byteCount } }
    var trashIsFull: Bool { data.trash.count >= Self.trashCountLimit || trashBytes >= Self.trashByteLimit }
    var canUndo: Bool { !undoStack.isEmpty || !data.trash.isEmpty }
    var undoTitle: String? { undoStack.last?.label }

    var needsAccessibility: Bool { board === NSPasteboard.general && data.mode == .stack && (!tapReady || keyboardStatus.secureInput) }

    func loadLibrary() {
        do {
            let library = try storage ?? Vault()
            data = try library.load()
            message = nil
            storage = library
            vaultAvailable = true
            consolidateLegacyStack()
            _ = purgeExpiredTrash()
        } catch {
            vaultAvailable = false
            notify(L("notify.vaultLocked"), persistent: true)
        }
    }

    private func consolidateLegacyStack() {
        let combinations = Set(data.compositions.map(\.name))
        let candidates = stack.filter { $0.fingerprint == nil && !combinations.contains($0.source) }
        let repeatedIDs = Set(Dictionary(grouping: candidates, by: \.title).values.filter { $0.count > 1 }.flatMap { $0.map(\.id) })
        let repeated = candidates.filter { repeatedIDs.contains($0.id) }
        guard !repeated.isEmpty else { return }
        var updated = data
        var newest: [String: UUID] = [:]
        for clip in repeated {
            guard let key = fingerprint(for: clip.id, clip: clip) else { continue }
            if let kept = newest[key] {
                updated.setUses(max(updated.uses(for: kept), updated.uses(for: clip.id)), for: kept)
                updated.removeFromStack(clip.id)
            } else { newest[key] = clip.id }
        }
        if updated.stack != data.stack { _ = commit(updated) }
    }

    func setKeyboardStatus(_ status: KeyboardStatus) {
        if keyboardStatus != status { keyboardStatus = status }
        if tapReady != status.tap { tapReady = status.tap }
    }

    func setPetScale(_ scale: Double) {
        let scale = PetSize.clamp(scale)
        guard scale != petScale else { return }
        petScale = scale
        if !preview { UserDefaults.standard.set(scale, forKey: "StackPaste.DesktopPetScale") }
    }

    func setLanguage(_ language: AppLanguage) {
        AppLocalization.shared.setLanguage(language)
        updateDisplay { $0.language = language }
    }
    func setPetPlacement(_ placement: PetPlacement) { updateDisplay { $0.petPlacement = placement } }
    func setWorkspaceTheme(_ theme: WorkspaceTheme) { updateDisplay { $0.theme = theme } }
    func setAccentTheme(_ accent: AccentTheme) { updateDisplay { $0.accent = accent } }
    func setMenuBarIconStyle(_ style: MenuBarIconStyle) { updateDisplay { $0.menuBarIconStyle = style } }
    func setShowStackCountInMenuBar(_ show: Bool) { updateDisplay { $0.showStackCountInMenuBar = show } }
    func setGlobalShortcutsEnabled(_ enabled: Bool) { updateDisplay { $0.globalShortcutsEnabled = enabled } }
    func setPopoverShortcut(_ preset: PopoverShortcutPreset) { updateDisplay { $0.popoverShortcut = preset } }
    func setModeShortcut(_ preset: ModeShortcutPreset) { updateDisplay { $0.modeShortcut = preset } }
    func setUndoShortcutEnabled(_ enabled: Bool) { updateDisplay { $0.undoShortcutEnabled = enabled } }

    private func updateDisplay(_ edit: (inout DisplayPreferences) -> Void) {
        var updated = displayPreferences
        edit(&updated)
        guard updated != displayPreferences else { return }
        displayPreferences = updated
        if !preview, let bytes = try? JSONEncoder().encode(updated) {
            UserDefaults.standard.set(bytes, forKey: "StackPaste.DisplayPreferences")
        }
    }

    func setSplitLines(_ enabled: Bool) {
        var updated = data
        updated.splitLines = enabled
        _ = commit(updated)
    }

    func setSplitRule(_ rule: SplitRule) {
        guard rule != data.splitRule else { return }
        var updated = data
        updated.splitRule = rule
        if commit(updated) {
            notify(rule == .off ? L("notify.splitOff") : L("notify.splitSet", rule.title))
        }
    }

    func setCustomSplitDelimiter(_ delimiter: String) {
        let limited = String(delimiter.prefix(16))
        let next = limited.isEmpty ? [] : [limited]
        guard next != data.customSplitDelimiters else { return }
        var updated = data
        updated.customSplitDelimiters = next
        _ = commit(updated)
    }

    func addCustomSplitDelimiter(_ raw: String) {
        let cleaned = String(raw.trimmingCharacters(in: .newlines).prefix(16))
        guard !cleaned.isEmpty, !data.customSplitDelimiters.contains(cleaned),
              data.customSplitDelimiters.count < 16 else { return }
        var updated = data
        updated.customSplitDelimiters.append(cleaned)
        _ = commit(updated)
    }

    func removeCustomSplitDelimiter(_ raw: String) {
        guard data.customSplitDelimiters.contains(raw) else { return }
        var updated = data
        updated.customSplitDelimiters.removeAll { $0 == raw }
        _ = commit(updated)
    }

    func setCustomSplitDelimiters(_ delimiters: [String], keepDelimiter: Bool? = nil) {
        var unique: [String] = []
        for item in delimiters {
            let cleaned = String(item.trimmingCharacters(in: .newlines).prefix(16))
            if !cleaned.isEmpty && !unique.contains(cleaned) {
                unique.append(cleaned)
                if unique.count >= 16 { break }
            }
        }
        var updated = data
        updated.customSplitDelimiters = unique
        if let keepDelimiter { updated.customSplitKeepDelimiter = keepDelimiter }
        guard updated.customSplitDelimiters != data.customSplitDelimiters
                || updated.customSplitKeepDelimiter != data.customSplitKeepDelimiter else { return }
        _ = commit(updated)
    }

    func setCustomSplitKeepDelimiter(_ keep: Bool) {
        guard keep != data.customSplitKeepDelimiter else { return }
        var updated = data
        updated.customSplitKeepDelimiter = keep
        _ = commit(updated)
    }

    func setTrashAutoEmpty(_ policy: TrashAutoEmptyPolicy) {
        guard policy != data.trashAutoEmpty else { return }
        var updated = data
        updated.trashAutoEmpty = policy
        if commit(updated) {
            let purged = purgeExpiredTrash()
            if purged > 0 {
                notify(L("notify.trashPolicyPurged", policy.shortTitle, purged))
            } else {
                notify(L("notify.trashPolicySet", policy.shortTitle))
            }
        }
    }

    @discardableResult
    func purgeExpiredTrash(now: Date = .now) -> Int {
        guard let retention = data.trashAutoEmpty.retentionInterval, !data.trash.isEmpty else { return 0 }
        let expired = data.trash.filter { now.timeIntervalSince($0.discardedAt) >= retention }
        guard !expired.isEmpty else { return 0 }
        let expiredIDs = Set(expired.map(\.id))
        let deletedExpiredIDs = Set(expired.filter { $0.reason == .deleted }.map(\.id))
        var updated = data
        updated.trash.removeAll { expiredIDs.contains($0.id) }
        let purgedHistoryIDs = Set(updated.history.filter {
            deletedExpiredIDs.contains($0.id) || (expiredIDs.contains($0.id) && $0.parentCopyID != nil)
        }.map(\.id))
        updated.history.removeAll { purgedHistoryIDs.contains($0.id) }
        if let currentID = currentClip?.id, purgedHistoryIDs.contains(currentID) {
            currentClip = nil
        }
        guard commit(updated) else { return 0 }
        purgedHistoryIDs.forEach { storage?.removePayload($0) }
        pruneUndoHistory(removing: purgedHistoryIDs)
        return expired.count
    }

    func setStackOrder(_ order: StackOrder) {
        guard order != data.stackOrder else { return }
        var updated = data
        updated.stackOrder = order
        if commit(updated) {
            notify(L("notify.orderSwitched", order.shortTitle))
        }
    }

    func toggleStackOrder() {
        setStackOrder(data.stackOrder == .lifo ? .fifo : .lifo)
    }

    func setModeSwitchPolicy(_ policy: ModeSwitchClipboardPolicy) {
        guard policy != data.modeSwitchPolicy else { return }
        var updated = data
        updated.modeSwitchPolicy = policy
        _ = commit(updated)
    }

    func setStackDuplicatePolicy(_ policy: StackDuplicatePolicy) {
        guard policy != data.stackDuplicatePolicy else { return }
        var updated = data
        updated.stackDuplicatePolicy = policy
        _ = commit(updated)
    }

    func adjustUses(for id: UUID, delta: Int) {
        guard data.stack.contains(id) else { return }
        let current = data.uses(for: id)
        let next = min(WorkspaceData.pasteLimit, max(1, current + delta))
        guard next != current else { return }
        var updated = data
        updated.setUses(next, for: id)
        _ = commit(updated)
    }

    func setAutoReturnToClassic(_ enabled: Bool) {
        guard enabled != data.autoReturnToClassicWhenEmpty else { return }
        var updated = data
        updated.autoReturnToClassicWhenEmpty = enabled
        _ = commit(updated)
    }

    func setPasteTextStyle(_ style: PasteTextStyle) {
        var updated = data
        updated.pasteTextStyle = style
        _ = commit(updated)
    }

    func togglePetActivity(_ activity: PetActivity) {
        updateDisplay {
            if !$0.petMotion.activities.insert(activity).inserted { $0.petMotion.activities.remove(activity) }
        }
    }

    func setPetMotionInterval(_ seconds: Int) {
        updateDisplay { $0.petMotion.intervalSeconds = seconds }
    }

    func reorderStack(_ orderFromTop: [UUID]) {
        guard Set(orderFromTop).count == orderFromTop.count else { return }
        let current = Set(data.stack)
        let ordered = orderFromTop.reversed().filter { current.contains($0) }
        let affected = Set(ordered)
        var iterator = ordered.makeIterator()
        let rearranged = data.stack.map { affected.contains($0) ? (iterator.next() ?? $0) : $0 }
        guard rearranged != data.stack else { return }
        var updated = data
        updated.stack = rearranged
        _ = commit(updated)
    }

    func setDesktopPet(_ show: Bool) {
        var updated = data
        updated.desktopPet = show
        _ = commit(updated)
    }

    func togglePin(_ id: UUID) {
        guard let index = data.history.firstIndex(where: { $0.id == id }) else { return }
        var updated = data
        let next = !updated.history[index].isPinned
        updated.history[index].pinned = next ? true : nil
        if commit(updated) {
            if currentClip?.id == id { currentClip = updated.history[index] }
            notify(next ? L("notify.pinned") : L("notify.unpinned"))
        }
    }

    func cachePageTitle(_ rawTitle: String, for id: UUID) {
        let cleaned = rawTitle.trimmed
        guard !cleaned.isEmpty, let index = data.history.firstIndex(where: { $0.id == id }) else { return }
        let truncated = String(cleaned.prefix(120))
        guard data.history[index].pageTitle != truncated else { return }
        var updated = data
        updated.history[index].pageTitle = truncated
        if commit(updated) && currentClip?.id == id {
            currentClip = updated.history[index]
        }
    }

    func captureIfChanged(source: String, bundle: String? = nil) {
        if #available(macOS 15.4, *), !preview {
            let denied = board.accessBehavior == .alwaysDeny
            if denied != clipboardDenied { clipboardDenied = denied }
        }
        guard vaultAvailable else { return }
        let count = board.changeCount
        guard count != observedCount else { return }
        let result = ClipboardPayload.inspect(board)
        guard count == board.changeCount else { return }
        observedCount = count
        manuallyStagedCount = nil
        overlayCount = nil
        latestPayload = nil
        bypassCurrent = false
        currentClip = nil
        switch result {
        case .payload(let payload):
            clipboardFeedback.send(.copy)
            latestPayload = payload
            var updated = data
            let owner = payload.sourceBundle.flatMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }
            let label = owner.flatMap { Bundle(url: $0)?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String }
                ?? owner?.deletingPathExtension().lastPathComponent ?? source
            let device = payload.fromUniversalClipboard ? L("device.universal") : localDevice
            let fp = payload.contentFingerprint

            // Run-length consecutive merging: ONLY merge when immediately repeating the exact same content
            // (e.g. A -> A). Non-consecutive repeats (A -> A -> B -> A) ALWAYS preserve true order as a new entry!
            let deletedIDs = Set(updated.trash.filter { $0.reason == .deleted }.map(\.id))
            let topHistoryIndex = updated.history.firstIndex(where: { $0.parentCopyID == nil && !deletedIDs.contains($0.id) })
            let isConsecutiveCopy: Bool = {
                guard let idx = topHistoryIndex else { return false }
                let latest = updated.history[idx]
                return self.fingerprint(for: latest.id, clip: latest) == fp
            }()

            let clip: Clip
            if isConsecutiveCopy, let idx = topHistoryIndex {
                var merged = updated.history.remove(at: idx)
                merged.source = label
                merged.sourceBundle = payload.sourceBundle ?? bundle ?? merged.sourceBundle
                merged.sourceDevice = device
                merged.date = .now
                merged.copiedInMode = updated.mode
                merged.copyCount = merged.totalCopies + 1
                updated.history.insert(merged, at: 0)
                clip = merged
            } else {
                let fresh = Clip(payload: payload, source: label, bundle: payload.sourceBundle ?? bundle,
                                 sourceDevice: device, copiedInMode: updated.mode)
                updated.history.insert(fresh, at: 0)
                clip = fresh
            }

            let lines = updated.mode == .stack ? lineEntries(payload, parent: clip) : []
            var extraStored: [(Clip, ClipboardPayload)] = []
            var pendingHUD: HUDNotice?
            var pendingMessage: String?

            if updated.mode == .classic {
                classicPayload = payload
                classicClip = clip
                if isConsecutiveCopy {
                    pendingMessage = L("notify.mergedCopies", clip.totalCopies)
                }
            } else if !lines.isEmpty {
                insertOrdered(lines, into: &updated, keepExistingBlock: clip.fingerprint, respectOrder: true)
                let pendingIDs = Set(updated.stack)
                extraStored = lines.filter { pendingIDs.contains($0.0.id) }
            } else {
                let adjacentStackID = updated.stackOrder == .lifo ? updated.stack.last : updated.stack.first
                let isAdjacentStackMatch: Bool = {
                    guard isConsecutiveCopy, let adjID = adjacentStackID else { return false }
                    let entry = updated.history.first(where: { $0.id == adjID })
                    return self.fingerprint(for: adjID, clip: entry) == fp
                }()

                if isAdjacentStackMatch, let adjID = adjacentStackID {
                    switch updated.stackDuplicatePolicy {
                    case .incrementUses:
                        let nextUses = min(WorkspaceData.pasteLimit, updated.uses(for: adjID) + 1)
                        updated.setUses(nextUses, for: adjID)
                        pendingHUD = HUDNotice(icon: "plus.circle.fill", mode: .stack,
                                               title: L("hud.usesIncremented", nextUses), subtitle: clip.title)
                    case .appendNew:
                        let child = Clip(payload: payload, source: label, bundle: payload.sourceBundle ?? bundle,
                                         date: .now, parentCopyID: clip.id, sourceDevice: device, copiedInMode: .stack)
                        updated.history.insert(child, at: 0)
                        appendSingle(child.id, into: &updated)
                        extraStored = [(child, payload)]
                        pendingHUD = HUDNotice(icon: "square.stack.3d.up.fill", mode: .stack,
                                               title: L("hud.pushedSeparate"), subtitle: clip.title)
                    case .deduplicate:
                        pendingMessage = L("notify.deduped", updated.uses(for: adjID))
                    }
                } else if updated.stack.contains(clip.id) {
                    // Edge case: consecutive copy after user manually reordered clip.id deeper in stack
                    let child = Clip(payload: payload, source: label, bundle: payload.sourceBundle ?? bundle,
                                     date: .now, parentCopyID: clip.id, sourceDevice: device, copiedInMode: .stack)
                    updated.history.insert(child, at: 0)
                    appendSingle(child.id, into: &updated)
                    extraStored = [(child, payload)]
                } else {
                    updated.trash.removeAll { $0.id == clip.id }
                    appendSingle(clip.id, into: &updated)
                }
            }

            currentClip = clip
            if commit(updated, adding: [(clip, payload)] + extraStored) {
                petActions.send(.write(max(1, extraStored.count)))
                if let pendingHUD { hudNotices.send(pendingHUD) }
                if let pendingMessage { notify(pendingMessage) }
            } else {
                bypassCurrent = true
            }
        case .empty:
            latestPayload = ClipboardPayload(items: [])
        case .protected, .unavailable:
            bypassCurrent = true
        }
    }

    func refreshCurrentPreview(source: String, bundle: String?) {
        captureIfChanged(source: source, bundle: bundle)
        guard data.mode == .classic, currentClip == nil, !clipboardDenied, vaultAvailable,
              case .payload(let payload) = ClipboardPayload.inspect(board) else { return }
        let clip = Clip(payload: payload, source: L("source.systemClipboard"), bundle: payload.sourceBundle,
                        sourceDevice: payload.fromUniversalClipboard ? L("device.universal") : nil,
                        copiedInMode: .classic)
        latestPayload = payload
        currentClip = clip
        if classicPayload == nil {
            classicPayload = payload
            classicClip = clip
        }
    }

    func setMode(_ mode: PasteMode, announce: Bool = false) {
        guard mode != data.mode else { return }
        autoReturnWork?.cancel()
        autoReturnWork = nil
        captureIfChanged(source: externalSource)

        // Snapshot current system pasteboard before leaving classic mode so isolation can restore it later.
        if data.mode == .classic && classicPayload == nil && !clipboardDenied {
            if case .payload(let payload) = ClipboardPayload.inspect(board) {
                classicPayload = payload
                classicClip = currentClip ?? Clip(payload: payload, source: L("source.systemClipboard"), bundle: payload.sourceBundle,
                                                  sourceDevice: payload.fromUniversalClipboard ? L("device.universal") : nil,
                                                  copiedInMode: .classic)
            }
        }

        var updated = data
        updated.mode = mode
        guard commit(updated) else { return }

        if mode == .classic {
            manuallyStagedCount = nil
            var restoredTitle: String?
            if data.modeSwitchPolicy == .isolate, let saved = classicPayload {
                if writeRestoredClassic(saved, preview: classicClip) {
                    restoredTitle = classicClip?.title
                }
            } else {
                restoreClipboard()
            }
            if announce {
                let subtitle = restoredTitle.map { L("hud.classicRestored", $0) } ?? L("hud.classicDefault")
                hudNotices.send(HUDNotice(icon: "doc.on.clipboard", mode: .classic, title: L("mode.classic"), subtitle: subtitle))
            }
        } else if announce {
            let subtitle = data.stack.isEmpty ? L("hud.stackEmptyHint", data.stackOrder.title)
                : L("hud.stackCount", data.stack.count, data.stackOrder.title)
            hudNotices.send(HUDNotice(icon: "square.stack.3d.up.fill", mode: .stack, title: L("mode.stack"), subtitle: subtitle))
        }
    }

    // The event tap keeps the original Cmd-V. Prepare the board before that event reaches the app.
    @discardableResult
    func preparePaste(source: String, bundle: String? = nil,
                      targetVerdict: ((PasteContentCapabilities) -> PasteTargetVerdict)? = nil) -> PasteDecision {
        guard vaultAvailable, data.mode == .stack, !clipboardDenied else { return .system }
        let count = board.changeCount
        if count != observedCount { captureIfChanged(source: source, bundle: bundle) }
        if manuallyStagedCount == count {
            let stagedContent = PasteContentCapabilities.from(clip: currentClip, payload: latestPayload)
            if let verdict = targetVerdict?(stagedContent), verdict == .notEditable {
                DispatchQueue.main.async { [weak self] in
                    self?.hudNotices.send(HUDNotice(icon: "text.cursor", mode: .stack,
                                                    title: L("hud.noCursorTitle"),
                                                    subtitle: L("hud.noCursorSub")))
                }
                return .blocked
            }
            manuallyStagedCount = nil
            clipboardFeedback.send(.paste)
            return .prepared
        }
        guard !bypassCurrent else { return .system }
        guard let id = data.stack.last else {
            DispatchQueue.main.async { [weak self] in
                self?.hudNotices.send(HUDNotice(icon: "tray", mode: .stack, title: L("hud.stackEmptyTitle"),
                                                subtitle: L("hud.stackEmptySub")))
            }
            return .blocked
        }
        let cached = currentClip?.id == id ? latestPayload : nil
        guard let payload = cached ?? fetch(id) else {
            return .blocked
        }
        let content = PasteContentCapabilities.from(clip: record(id), payload: payload)
        if let verdict = targetVerdict?(content), verdict == .notEditable {
            DispatchQueue.main.async { [weak self] in
                self?.hudNotices.send(HUDNotice(icon: "text.cursor", mode: .stack,
                                                title: L("hud.noCursorTitle"),
                                                subtitle: L("hud.noCursorSub")))
            }
            return .blocked
        }
        guard let selection = pasteRepresentation(payload),
              replaceClipboard(forPaste: selection) else {
            return .blocked
        }
        consumeUse(id, bytes: payload.byteCount)
        clipboardFeedback.send(.paste)
        return .prepared
    }

    func stageTopForStandardPaste() -> Bool {
        let app = NSWorkspace.shared.frontmostApplication
        captureIfChanged(source: app?.localizedName ?? L("source.systemClipboard"), bundle: app?.bundleIdentifier)
        guard data.mode == .stack, let id = data.stack.last,
              let clip = data.history.first(where: { $0.id == id }), let payload = fetch(id),
              let selection = pasteRepresentation(payload) else { return false }
        if tapReady && !keyboardStatus.secureInput && !bypassCurrent {
            guard replaceClipboard(forPaste: selection) else { return false }
        } else {
            guard writeCopy(selection, preview: clip) else { return false }
        }
        manuallyStagedCount = observedCount
        consumeUse(id, bytes: payload.byteCount)
        notify(L("notify.stagedTop"))
        return true
    }

    private func pasteRepresentation(_ payload: ClipboardPayload) -> ClipboardPayload? {
        let selection = payload.forPaste(style: data.pasteTextStyle)
        if selection == nil { notify(L("notify.noPlainTextForPaste")) }
        return selection
    }

    private func consumeUse(_ id: UUID, bytes: Int) {
        let wasFull = trashIsFull
        var updated = data
        let uses = updated.uses(for: id)
        if uses > 1 {
            updated.setUses(uses - 1, for: id)
            data = updated
            schedulePasteSave()
            return
        }
        updated.removeFromStack(id)
        updated.trash.removeAll { $0.id == id }
        updated.trash.append(DiscardedNote(id: id, discardedAt: .now, byteCount: bytes, reason: .popped))
        let nowEmpty = updated.stack.isEmpty
        let shouldAutoReturn = nowEmpty && updated.autoReturnToClassicWhenEmpty
        data = updated
        schedulePasteSave()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.petActions.send(.discard)
            if !wasFull && self.trashIsFull { self.notify(L("notify.trashNearlyFull")) }
            if shouldAutoReturn {
                self.autoReturnWork?.cancel()
                let work = DispatchWorkItem { [weak self] in
                    guard let self, self.data.mode == .stack, self.data.stack.isEmpty,
                          self.data.autoReturnToClassicWhenEmpty else { return }
                    self.setMode(.classic, announce: false)
                    self.hudNotices.send(HUDNotice(icon: "checkmark.circle.fill", mode: .classic,
                                                   title: L("hud.autoReturnedTitle"),
                                                   subtitle: self.data.modeSwitchPolicy == .isolate && self.classicClip != nil
                                                       ? L("hud.autoReturnedSub") : nil))
                }
                self.autoReturnWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
            }
        }
    }

    private func schedulePasteSave() {
        writePending = true
        guard writeWork == nil else { return }
        let task = DispatchWorkItem { [weak self] in self?.flushPendingChanges() }
        writeWork = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: task)
    }

    func flushPendingChanges() {
        writeWork?.cancel()
        writeWork = nil
        guard writePending, let storage else { return }
        do {
            try storage.save(data)
            writePending = false
        } catch {
            notify(L("notify.diskSaveError"), persistent: true)
        }
    }

    private func pushUndo(_ label: String) {
        undoStack.append(UndoSnapshot(stack: data.stack, remainingUses: data.remainingUses, trash: data.trash, label: label))
        if undoStack.count > Self.undoLimit {
            undoStack.removeFirst(undoStack.count - Self.undoLimit)
        }
    }

    private func pruneUndoHistory(removing purged: Set<UUID>) {
        guard !purged.isEmpty else { return }
        undoStack = undoStack.map { snap in
            UndoSnapshot(
                stack: snap.stack.filter { !purged.contains($0) },
                remainingUses: snap.remainingUses.filter { !purged.contains($0.key) },
                trash: snap.trash.filter { !purged.contains($0.id) },
                label: snap.label
            )
        }
    }

    func undoPop(_ id: UUID? = nil, announce: Bool = false) {
        let targetNote: DiscardedNote? = {
            if let id { return data.trash.first { $0.id == id } }
            return data.trash.last(where: { $0.reason == .popped }) ?? data.trash.last
        }()
        guard let note = targetNote else { return }
        let target = note.id
        captureIfChanged(source: externalSource)
        var updated = data
        updated.trash.removeAll { $0.id == target }
        if let topID = updated.stack.last,
           let targetKey = fingerprint(for: target),
           fingerprint(for: topID) == targetKey {
            guard updated.uses(for: topID) < WorkspaceData.pasteLimit else {
                notify(L("notify.pasteLimitReached"))
                return
            }
            updated.setUses(updated.uses(for: topID) + 1, for: topID)
        } else {
            updated.stack.append(target)
        }
        if commit(updated) {
            if currentClip?.id == target { manuallyStagedCount = nil }
            petActions.send(.recover)
            notify(L("notify.restoredToTop"))
            if announce {
                let title = record(target)?.title ?? L("hud.restoredFallbackTitle")
                hudNotices.send(HUDNotice(icon: "arrow.uturn.backward.circle.fill", mode: data.mode,
                                          title: L("hud.restoredToTopTitle"), subtitle: title))
            }
        }
    }

    func restoreFromTrash(_ id: UUID) {
        guard let note = data.trash.first(where: { $0.id == id }) else { return }
        if note.reason == .popped {
            undoPop(id)
            return
        }
        pushUndo(L("undo.restoreTrashOne"))
        var updated = data
        updated.trash.removeAll { $0.id == id }
        if commit(updated) {
            petActions.send(.recover)
            notify(L("notify.restoredToHistory"))
        }
    }

    func restoreMultipleFromTrash(_ ids: [UUID]) {
        let targetSet = Set(ids)
        let notes = data.trash.filter { targetSet.contains($0.id) }
        guard !notes.isEmpty else { return }
        pushUndo(L("undo.restoreTrashMany", notes.count))
        var updated = data
        for note in notes {
            updated.trash.removeAll { $0.id == note.id }
            if note.reason == .popped && !updated.stack.contains(note.id) {
                updated.stack.append(note.id)
            }
        }
        if commit(updated) {
            petActions.send(.recover)
            notify(L("notify.restoredMany", notes.count))
        }
    }

    @discardableResult
    func undoLastAction(announce: Bool = false) -> Bool {
        if let snapshot = undoStack.popLast() {
            let validIDs = Set(data.history.map(\.id))
            var updated = data
            updated.stack = snapshot.stack.filter { validIDs.contains($0) }
            let stackSet = Set(updated.stack)
            updated.remainingUses = snapshot.remainingUses.filter { stackSet.contains($0.key) }
            var seenTrash: Set<UUID> = []
            updated.trash = snapshot.trash.filter {
                validIDs.contains($0.id) && !stackSet.contains($0.id) && seenTrash.insert($0.id).inserted
            }
            if commit(updated) {
                petActions.send(.recover)
                notify(L("notify.undone", snapshot.label))
                if announce {
                    hudNotices.send(HUDNotice(icon: "arrow.uturn.backward.circle.fill", mode: data.mode,
                                              title: L("hud.undoneTitle"), subtitle: snapshot.label))
                }
                return true
            }
            return false
        }
        guard let last = data.trash.last else { return false }
        if last.reason == .deleted {
            restoreFromTrash(last.id)
        } else {
            undoPop(last.id, announce: announce)
        }
        return true
    }

    @discardableResult
    func softDeleteClips(_ ids: [UUID], fromStackOnly: Bool = false) -> Int {
        var orderedUnique: [UUID] = []
        var seen: Set<UUID> = []
        let lookup = Dictionary(uniqueKeysWithValues: data.history.map { ($0.id, $0) })
        for id in ids where seen.insert(id).inserted && lookup[id] != nil {
            if fromStackOnly {
                if data.stack.contains(id) { orderedUnique.append(id) }
            } else {
                orderedUnique.append(id)
            }
        }
        guard !orderedUnique.isEmpty else { return 0 }
        let label = fromStackOnly ? L("undo.removeFromStackMany", orderedUnique.count) : L("undo.deleteMany", orderedUnique.count)
        pushUndo(label)

        let wasFull = trashIsFull
        var updated = data
        let now = Date()
        for id in orderedUnique {
            updated.removeFromStack(id)
            updated.trash.removeAll { $0.id == id }
            let bytes = lookup[id]?.byteCount ?? 0
            updated.trash.append(DiscardedNote(id: id, discardedAt: now, byteCount: bytes,
                                               reason: fromStackOnly ? .popped : .deleted))
        }
        if !fromStackOnly, let currentID = currentClip?.id, seen.contains(currentID) {
            currentClip = nil
        }
        guard commit(updated) else {
            _ = undoStack.popLast()
            return 0
        }
        petActions.send(.discard)
        let suffix = !wasFull && trashIsFull ? L("notify.trashHintFull") : L("notify.trashHintUndo")
        if fromStackOnly {
            notify(L("notify.movedOutToTrash", orderedUnique.count, suffix))
        } else {
            notify(L("notify.movedToTrash", orderedUnique.count, suffix))
        }
        return orderedUnique.count
    }

    @discardableResult
    func permanentlyDeleteFromTrash(_ ids: [UUID]) -> Int {
        let targetSet = Set(ids)
        let notes = data.trash.filter { targetSet.contains($0.id) }
        guard !notes.isEmpty else { return 0 }
        let noteIDs = Set(notes.map(\.id))
        let deletedIDs = Set(notes.filter { $0.reason == .deleted }.map(\.id))
        var updated = data
        updated.trash.removeAll { noteIDs.contains($0.id) }
        let purgedHistoryIDs = Set(updated.history.filter {
            deletedIDs.contains($0.id) || (noteIDs.contains($0.id) && $0.parentCopyID != nil)
        }.map(\.id))
        updated.history.removeAll { purgedHistoryIDs.contains($0.id) }
        if let currentID = currentClip?.id, purgedHistoryIDs.contains(currentID) {
            currentClip = nil
        }
        guard commit(updated) else { return 0 }
        purgedHistoryIDs.forEach { storage?.removePayload($0) }
        pruneUndoHistory(removing: purgedHistoryIDs)
        notify(L("notify.purgedMany", notes.count))
        return notes.count
    }

    func emptyTrash(deleteFromHistory: Bool = false) {
        let allTrashIDs = Set(data.trash.map(\.id))
        guard !allTrashIDs.isEmpty else { return }
        let deletedIDs = Set(data.trash.filter { $0.reason == .deleted }.map(\.id))
        var updated = data
        let removedFromHistory: Set<UUID>
        if deleteFromHistory {
            removedFromHistory = allTrashIDs
            updated.history.removeAll { allTrashIDs.contains($0.id) }
        } else {
            let purgeSet = Set(updated.history.filter {
                deletedIDs.contains($0.id) || (allTrashIDs.contains($0.id) && $0.parentCopyID != nil)
            }.map(\.id))
            removedFromHistory = purgeSet
            updated.history.removeAll { purgeSet.contains($0.id) }
        }
        updated.trash.removeAll()
        if let currentID = currentClip?.id, removedFromHistory.contains(currentID) {
            currentClip = nil
        }
        if commit(updated) {
            removedFromHistory.forEach { storage?.removePayload($0) }
            pruneUndoHistory(removing: removedFromHistory)
            undoStack.removeAll()
            notify(deleteFromHistory ? L("notify.emptiedTrashAll") : L("notify.emptiedTrashKeep"))
        }
    }

    func restoreClipboard() {
        guard let count = overlayCount else { return }
        overlayCount = nil
        guard board.changeCount == count, let payload = latestPayload else { return }
        if !payload.write(to: board) { notify(L("notify.restoreClipboardFailed")) }
        observedCount = board.changeCount
    }

    func removeFromStack(_ id: UUID) {
        guard data.stack.contains(id) else { return }
        pushUndo(L("undo.removeFromStackOne"))
        var updated = data
        updated.removeFromStack(id)
        if !commit(updated) { _ = undoStack.popLast() }
    }

    func clearStack() {
        guard !data.stack.isEmpty else { return }
        pushUndo(L("undo.clearStack", data.stack.count))
        var updated = data
        updated.stack.removeAll()
        updated.remainingUses.removeAll()
        if commit(updated) {
            manuallyStagedCount = nil
            restoreClipboard()
            notify(L("notify.clearedStack"))
        } else {
            _ = undoStack.popLast()
        }
    }

    func deleteClip(_ id: UUID) {
        _ = softDeleteClips([id], fromStackOnly: false)
    }

    func clearHistory() {
        let removed = data.history.map(\.id)
        var updated = data
        updated.history.removeAll()
        updated.trash.removeAll()
        updated.stack.removeAll()
        updated.remainingUses.removeAll()
        if commit(updated) {
            undoStack.removeAll()
            manuallyStagedCount = nil
            restoreClipboard()
            removed.forEach { storage?.removePayload($0) }
        }
    }

    func address(for clip: Clip) -> URL? {
        if let address = clip.sourceAddress.flatMap(ClipboardPayload.address) { return address }
        return (try? storage?.payload(clip.id))?.sourceAddress
    }

    func record(_ id: UUID) -> Clip? {
        if currentClip?.id == id { return currentClip }
        return data.history.first { $0.id == id }
    }

    func snippetDraft(from clip: Clip) -> Snippet {
        let payload = (currentClip?.id == clip.id ? latestPayload : nil) ?? (try? storage?.payload(clip.id))
        let raw = payload?.previewText ?? clip.sourceAddress ?? clip.title
        let kind = ClipboardKind.snippetKinds.contains(clip.displayKind) ? clip.displayKind : .text
        let defaultName = clip.pageTitle ?? String(clip.title.prefix(20))
        return Snippet(name: defaultName, kind: kind, value: raw)
    }

    func canSplitLines(_ clip: Clip) -> Bool {
        splitCount(for: clip, using: .line) > 1
    }

    func splitCount(for clip: Clip, using rule: SplitRule) -> Int {
        guard [.text, .code, .other].contains(clip.displayKind), rule != .off else { return 0 }
        let payload = (currentClip?.id == clip.id ? latestPayload : nil) ?? (try? storage?.payload(clip.id))
        return payload?.splitParts(using: rule,
                                   customDelimiters: data.customSplitDelimiters,
                                   keepDelimiter: data.customSplitKeepDelimiter,
                                   allowNonText: true).count ?? 0
    }

    func availableSplitRules(for clip: Clip) -> [(rule: SplitRule, count: Int)] {
        guard [.text, .code, .other].contains(clip.displayKind) else { return [] }
        let payload = (currentClip?.id == clip.id ? latestPayload : nil) ?? (try? storage?.payload(clip.id))
        guard let payload else { return [] }
        return SplitRule.activeCases.compactMap { rule in
            let count = payload.splitParts(using: rule,
                                           customDelimiters: data.customSplitDelimiters,
                                           keepDelimiter: data.customSplitKeepDelimiter,
                                           allowNonText: true).count
            return count >= 2 ? (rule, count) : nil
        }
    }

    func loadPreview(_ clip: Clip, completion: @escaping (ClipDetail) -> Void) {
        let current = currentClip?.id == clip.id ? latestPayload : nil
        let storage = self.storage
        thumbnailQueue.async {
            let payload = current ?? (try? storage?.payload(clip.id))
            let detail: ClipDetail
            if clip.displayKind == .image, let image = payload?.thumbnail(maxPixels: 2048) {
                detail = .image(image, pixelSize: payload?.imagePixelSize)
            } else if clip.displayKind == .link, let url = payload?.webPreviewURL ?? clip.webURL {
                let raw = payload?.previewText ?? clip.sourceAddress ?? url.absoluteString
                detail = .web(url, rawText: raw)
            } else if let files = payload?.files, !files.isEmpty {
                detail = .files(files)
            } else if clip.displayKind.isSensitive, let raw = payload?.previewText {
                detail = .sensitive(masked: ClipboardKind.mask(raw), raw: raw, kind: clip.displayKind)
            } else if let text = payload?.previewText {
                detail = .text(text, isCode: clip.displayKind == .code,
                               colorSwatch: clip.displayKind == .color ? ClipboardKind.parsedColor(text) : nil)
            } else {
                detail = .unavailable
            }
            DispatchQueue.main.async { completion(detail) }
        }
    }

    func stageDirectPaste(_ clip: Clip) -> Bool {
        captureIfChanged(source: externalSource)
        guard !clipboardDenied, !bypassCurrent else {
            notify(L("notify.clipboardProtected"))
            return false
        }
        let current = currentClip?.id == clip.id ? latestPayload : nil
        guard let payload = current ?? fetch(clip.id) else { return false }
        if data.mode == .classic { return writeCopy(payload, preview: clip) }
        guard let selection = pasteRepresentation(payload) else { return false }
        return replaceClipboard(forPaste: selection)
    }

    func didSendDirectPaste() { clipboardFeedback.send(.paste) }

    func openAddress(_ url: URL) {
        if url.isFileURL { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        else { NSWorkspace.shared.open(url) }
    }

    func appIcon(for clip: Clip) -> NSImage? {
        let key = (clip.sourceBundle ?? clip.source) as NSString
        if let icon = appIcons.object(forKey: key) { return icon }
        let bundleURL = clip.sourceBundle.flatMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }
        let sourceApp = NSWorkspace.shared.runningApplications.first { $0.localizedName == clip.source }
        let icon = bundleURL.map { NSWorkspace.shared.icon(forFile: $0.path) } ?? sourceApp?.icon
        if let icon { appIcons.setObject(icon, forKey: key) }
        return icon
    }

    func thumbnail(for clip: Clip) -> NSImage? { thumbnails.object(forKey: clip.id as NSUUID) }

    func displayAddress(for clip: Clip) -> URL? {
        clip.sourceAddress.flatMap(ClipboardPayload.address) ?? legacyAddresses[clip.id]
    }

    func loadDetails(for clip: Clip) {
        let imageNeeded = clip.displayKind == .image && thumbnail(for: clip) == nil && !missingThumbnails.contains(clip.id)
        let addressNeeded = clip.sourceAddress == nil && !completedAddresses.contains(clip.id) && [.image, .file, .link].contains(clip.displayKind)
        guard (imageNeeded || addressNeeded), !thumbnailJobs.contains(clip.id), let storage else { return }
        thumbnailJobs.insert(clip.id)
        let current = currentClip?.id == clip.id ? latestPayload : nil
        thumbnailQueue.async { [weak self] in
            let payload = current ?? (try? storage.payload(clip.id))
            let image = imageNeeded ? payload?.thumbnail() : nil
            let address = addressNeeded ? payload?.sourceAddress : nil
            DispatchQueue.main.async {
                guard let self else { return }
                self.thumbnailJobs.remove(clip.id)
                if addressNeeded { self.completedAddresses.insert(clip.id) }
                if imageNeeded && image == nil { self.missingThumbnails.insert(clip.id) }
                if let image {
                    self.thumbnails.totalCostLimit = 12 * 1024 * 1024
                    self.thumbnails.setObject(image, forKey: clip.id as NSUUID, cost: 192 * 192 * 4)
                }
                if let address { self.legacyAddresses[clip.id] = address }
                if image != nil || address != nil { self.thumbnailRevision += 1 }
            }
        }
    }

    func draft(for clip: Clip?) -> StackDraft {
        let original = clip.flatMap { try? storage?.payload($0.id) }
        return StackDraft(clip: clip, original: original, text: original?.plainText ?? "",
                          address: clip.flatMap { address(for: $0)?.absoluteString } ?? "",
                          pasteCount: clip.map { data.uses(for: $0.id) } ?? 1)
    }

    func saveDraft(_ draft: StackDraft) -> Bool {
        captureIfChanged(source: externalSource)
        let payload: ClipboardPayload
        if let file = draft.file { payload = ClipboardPayload(file: file) }
        else if let original = draft.original, draft.text == (original.plainText ?? "") { payload = original }
        else if !draft.text.trimmed.isEmpty { payload = ClipboardPayload(text: draft.text) }
        else { return false }
        let originalAddress = draft.clip.flatMap { address(for: $0) }
        let suppliedAddress = ClipboardPayload.address(draft.address)
        guard draft.address.trimmed.isEmpty || suppliedAddress != nil else { return false }
        guard (1...WorkspaceData.pasteLimit).contains(draft.pasteCount) else { return false }
        var updated = data
        if let original = draft.clip, payload == draft.original, suppliedAddress == originalAddress {
            guard updated.stack.contains(original.id) else { return false }
            updated.setUses(draft.pasteCount, for: original.id)
            return commit(updated)
        }
        let address = suppliedAddress == originalAddress && payload != draft.original ? nil : suppliedAddress
        let clip = Clip(payload: payload, source: draft.clip?.source ?? L("app.name"),
                        bundle: draft.clip?.sourceBundle ?? Bundle.main.bundleIdentifier, address: address,
                        sourceDevice: draft.clip?.sourceDevice ?? localDevice, copiedInMode: .stack)
        let duplicate = pendingMatch(clip.fingerprint, excluding: draft.clip?.id)
        if let replacing = draft.clip {
            if let duplicate { updated.removeFromStack(duplicate) }
            guard let index = updated.stack.firstIndex(of: replacing.id) else { return false }
            updated.stack[index] = clip.id
            updated.remainingUses[replacing.id] = nil
        } else if let duplicate {
            guard let index = updated.stack.firstIndex(of: duplicate) else { return false }
            updated.stack[index] = clip.id
            updated.remainingUses[duplicate] = nil
        } else {
            appendSingle(clip.id, into: &updated)
        }
        updated.setUses(draft.pasteCount, for: clip.id)
        updated.history.insert(clip, at: 0)
        if commit(updated, adding: [(clip, payload)]) {
            if draft.clip == nil { petActions.send(.write(1)) }
            return true
        }
        return false
    }

    func copyClip(_ clip: Clip) {
        captureIfChanged(source: externalSource)
        let current = currentClip?.id == clip.id ? latestPayload : nil
        guard let payload = current ?? fetch(clip.id),
              writeCopy(payload, preview: clip, animate: true) else { return }
        if data.mode == .stack, data.history.contains(where: { $0.id == clip.id }) {
            guard enqueueExisting(clip, payload: payload) else { return }
            notify(L("notify.copiedAndQueued"))
        } else {
            notify(L("notify.copied"))
        }
        petActions.send(.write(1))
    }

    func copyPlainText(_ clip: Clip) {
        captureIfChanged(source: externalSource)
        let current = currentClip?.id == clip.id ? latestPayload : nil
        guard let payload = current ?? fetch(clip.id), let text = payload.previewText, !text.isEmpty else {
            notify(L("notify.noPlainText"))
            return
        }
        let plainPayload = ClipboardPayload(text: text)
        guard writeCopy(plainPayload, preview: clip, animate: true) else { return }
        notify(L("notify.copiedPlainText"))
    }

    func copyMergedLines(_ clip: Clip) {
        captureIfChanged(source: externalSource)
        let current = currentClip?.id == clip.id ? latestPayload : nil
        guard let payload = current ?? fetch(clip.id), let text = payload.previewText, !text.isEmpty else {
            notify(L("notify.noMergeableText"))
            return
        }
        let merged = ClipboardKind.mergeHardLineBreaks(text)
        let mergedPayload = ClipboardPayload(text: merged)
        guard writeCopy(mergedPayload, preview: clip, animate: true) else { return }
        notify(L("notify.copiedMergedLines"))
    }

    func splitClipIntoStack(_ clip: Clip, rule: SplitRule = .line,
                            customDelimiters: [String]? = nil, keepDelimiter: Bool? = nil) {
        captureIfChanged(source: externalSource)
        let current = currentClip?.id == clip.id ? latestPayload : nil
        guard let payload = current ?? fetch(clip.id) else { return }
        let delimiters = customDelimiters ?? data.customSplitDelimiters
        let keep = keepDelimiter ?? data.customSplitKeepDelimiter
        let rawParts = payload.splitParts(using: rule, customDelimiters: delimiters,
                                          keepDelimiter: keep, allowNonText: true)
        guard rawParts.count > 1 else {
            queueClip(clip)
            return
        }
        let capped = Array(rawParts.prefix(SplitRule.maxAutoSplitCount))
        let additions = capped.map { piece -> (Clip, ClipboardPayload) in
            let part = ClipboardPayload(text: piece)
            return (Clip(payload: part, source: clip.source, bundle: clip.sourceBundle,
                         date: .now, parentCopyID: clip.id, sourceDevice: clip.sourceDevice, copiedInMode: .stack), part)
        }
        var updated = data
        updated.mode = .stack
        insertOrdered(additions, into: &updated, respectOrder: false)
        let pendingIDs = Set(updated.stack)
        if commit(updated, adding: additions.filter { pendingIDs.contains($0.0.id) }) {
            petActions.send(.write(additions.count))
            let suffix = rawParts.count > capped.count ? L("notify.truncatedCap", capped.count) : ""
            notify(L("notify.splitQueued", rule.title, additions.count, suffix))
        }
    }

    func queueClip(_ clip: Clip) {
        captureIfChanged(source: externalSource)
        guard let payload = fetch(clip.id), enqueueExisting(clip, payload: payload) else { return }
        petActions.send(.write(1))
        notify(L("notify.queuedTop"))
    }

    func queueClips(_ ids: [UUID]) {
        let valid = ids.filter { id in data.history.contains { $0.id == id } }
        guard !valid.isEmpty else { return }
        pushUndo(L("undo.batchQueue", valid.count))
        var updated = data
        for id in valid.reversed() {
            updated.stack.removeAll { $0 == id }
            updated.stack.append(id)
            updated.trash.removeAll { $0.id == id }
        }
        if commit(updated) {
            petActions.send(.write(valid.count))
            notify(L("notify.batchQueuedTop", valid.count))
        } else {
            _ = undoStack.popLast()
        }
    }

    private func enqueueExisting(_ clip: Clip, payload: ClipboardPayload) -> Bool {
        guard data.history.contains(where: { $0.id == clip.id }) else { return false }
        var updated = data
        let target = updated.stack.contains(clip.id) ? clip.id : pendingMatch(clip.fingerprint)
        let lines = target == nil ? lineEntries(payload, parent: clip) : []
        if !lines.isEmpty {
            insertOrdered(lines, into: &updated, keepExistingBlock: clip.fingerprint, respectOrder: false)
        } else {
            let id = target ?? clip.id
            updated.stack.removeAll { $0 == id }
            updated.stack.append(id)
            updated.trash.removeAll { $0.id == id }
        }
        guard updated.stack != data.stack else { return true }
        let pendingIDs = Set(updated.stack)
        return commit(updated, adding: lines.filter { pendingIDs.contains($0.0.id) })
    }

    func copySnippet(_ snippet: Snippet) {
        copy(ClipboardPayload(text: snippet.value), title: ClipboardKind.safePreview(snippet.name), kind: snippet.kind)
    }

    func copyComposition(_ composition: Composition) {
        let snippets = resolved(composition)
        guard !snippets.isEmpty, snippets.count <= Composition.limit else {
            notify(L("notify.comboLimit", Composition.limit))
            return
        }
        captureIfChanged(source: externalSource)
        guard vaultAvailable else { return }
        let additions = snippets.map { snippet in
            let payload = ClipboardPayload(text: snippet.value)
            return (Clip(payload: payload, source: composition.name, title: ClipboardKind.safePreview(snippet.name),
                         kind: snippet.kind, sourceDevice: localDevice, copiedInMode: .stack), payload)
        }
        guard let first = additions.first, writeCopy(first.1, preview: first.0, animate: true) else { return }
        var updated = data
        updated.mode = .stack
        insertOrdered(additions, into: &updated, respectOrder: false)
        if commit(updated, adding: additions) {
            petActions.send(.write(additions.count))
            notify(L("notify.queuedInOrder", additions.count))
        }
    }

    private func appendSingle(_ id: UUID, into updated: inout WorkspaceData) {
        switch updated.stackOrder {
        case .lifo: updated.stack.append(id)
        case .fifo: updated.stack.insert(id, at: 0)
        }
    }

    private func lineEntries(_ payload: ClipboardPayload, parent: Clip) -> [(Clip, ClipboardPayload)] {
        guard data.splitRule != .off, parent.parentCopyID == nil else { return [] }
        let parts = payload.splitParts(using: data.splitRule,
                                       customDelimiters: data.customSplitDelimiters,
                                       keepDelimiter: data.customSplitKeepDelimiter)
        guard parts.count >= 2 else { return [] }
        guard parts.count <= SplitRule.maxAutoSplitCount else {
            notify(L("notify.autoSplitCapExceeded", SplitRule.maxAutoSplitCount))
            return []
        }
        return parts.map { piece in
            let part = ClipboardPayload(text: piece)
            return (Clip(payload: part, source: parent.source, bundle: parent.sourceBundle,
                         date: parent.date, parentCopyID: parent.id, sourceDevice: parent.sourceDevice,
                         copiedInMode: .stack), part)
        }
    }

    private func insertOrdered(_ additions: [(Clip, ClipboardPayload)], into updated: inout WorkspaceData,
                               keepExistingBlock: String? = nil, respectOrder: Bool = false) {
        let keys = additions.compactMap { $0.0.fingerprint }
        let newKeys = Set(keys)
        var existingUses: [String: [Int]] = [:]
        let entries = Dictionary(uniqueKeysWithValues: data.history.map { ($0.id, $0) })
        let matches: [(UUID, String)] = data.stack.reversed().compactMap { id in
            guard let key = fingerprint(for: id, clip: entries[id]), newKeys.contains(key) else { return nil }
            return (id, key)
        }
        for (id, key) in matches { existingUses[key, default: []].append(data.uses(for: id)) }
        if let keepExistingBlock, !matches.isEmpty {
            var groups: [UUID: [String: Int]] = [:]
            for (id, key) in matches {
                guard let parent = entries[id]?.parentCopyID, entries[parent]?.fingerprint == keepExistingBlock else { continue }
                groups[parent, default: [:]][key, default: 0] += 1
            }
            let required = Dictionary(grouping: keys, by: { $0 }).mapValues(\.count)
            if groups.values.contains(where: { group in required.allSatisfy { group[$0.key, default: 0] >= $0.value } }) { return }
        }
        let replaced = Set(matches.map(\.0))
        updated.stack.removeAll { replaced.contains($0) }
        for id in replaced { updated.remainingUses[id] = nil }
        var offsets: [String: Int] = [:]
        for (clip, _) in additions {
            guard let key = clip.fingerprint, let uses = existingUses[key] else { continue }
            let offset = offsets[key, default: 0]
            if uses.indices.contains(offset) {
                updated.setUses(uses[offset], for: clip.id)
                offsets[key] = offset + 1
            }
        }
        updated.history.insert(contentsOf: additions.map { $0.0 }, at: 0)
        let orderedIDs = additions.reversed().map { $0.0.id }
        if respectOrder && updated.stackOrder == .fifo {
            updated.stack.insert(contentsOf: orderedIDs, at: 0)
        } else {
            updated.stack.append(contentsOf: orderedIDs)
        }
    }

    func saveSnippet(_ snippet: Snippet) -> Bool {
        var updated = data
        if let index = updated.snippets.firstIndex(where: { $0.id == snippet.id }) {
            updated.snippets[index] = snippet
        } else {
            updated.snippets.append(snippet)
        }
        return commit(updated)
    }

    func deleteSnippet(_ id: UUID) {
        var updated = data
        updated.snippets.removeAll { $0.id == id }
        for index in updated.compositions.indices { updated.compositions[index].components.removeAll { $0 == id } }
        _ = commit(updated)
    }

    func saveComposition(_ composition: Composition) -> Bool {
        guard (1...Composition.limit).contains(composition.components.count) else { return false }
        var updated = data
        if let index = updated.compositions.firstIndex(where: { $0.id == composition.id }) {
            updated.compositions[index] = composition
        } else {
            updated.compositions.append(composition)
        }
        return commit(updated)
    }

    func deleteComposition(_ id: UUID) {
        var updated = data
        updated.compositions.removeAll { $0.id == id }
        _ = commit(updated)
    }

    func resolved(_ composition: Composition) -> [Snippet] {
        let lookup = Dictionary(uniqueKeysWithValues: data.snippets.map { ($0.id, $0) })
        return composition.components.compactMap { lookup[$0] }
    }

    func exportArchive() throws -> Data {
        guard vaultAvailable, let storage else { throw ClipboardArchive.Error.unavailable }
        let snapshot = data
        var payloads: [UUID: ClipboardPayload] = [:]
        for clip in snapshot.history { payloads[clip.id] = try storage.payload(clip.id) }
        return try StackPasteArchive(workspace: snapshot, payloads: payloads).encoded()
    }

    func importArchive(_ archive: ClipboardArchive) throws -> (added: Int, skipped: Int) {
        guard vaultAvailable else { throw ClipboardArchive.Error.unavailable }
        var updated = data
        var existing = Set(updated.history.map(\.id))
        var additions: [(Clip, ClipboardPayload)] = []
        var skipped = 0
        switch archive {
        case let .pasteNow(entries, invalid):
            skipped = invalid
            struct RecordKey: Hashable { let fingerprint: String; let date: Date; let source: String }
            var records = Set(updated.history.compactMap { clip -> RecordKey? in
                guard let signature = fingerprint(for: clip.id, clip: clip) else { return nil }
                return RecordKey(fingerprint: signature, date: clip.date, source: clip.sourceBundle ?? clip.source)
            })
            for (clip, payload) in entries {
                if let signature = clip.fingerprint,
                   records.insert(RecordKey(fingerprint: signature, date: clip.date, source: clip.sourceBundle ?? clip.source)).inserted {
                    additions.append((clip, payload))
                } else { skipped += 1 }
            }
        case .stackPaste(let backup):
            for clip in backup.workspace.history {
                guard existing.insert(clip.id).inserted, let payload = backup.payloads[clip.id] else { skipped += 1; continue }
                additions.append((clip, payload))
            }
            let newIDs = Set(additions.map { $0.0.id })
            let pendingKeys = Set(updated.stack.compactMap { fingerprint(for: $0) })
            let occupied = Set(updated.stack).union(updated.trash.map(\.id))
            for id in backup.workspace.stack where !occupied.contains(id) {
                guard let payload = backup.payloads[id], !pendingKeys.contains(payload.contentFingerprint) else { continue }
                updated.stack.append(id)
                updated.setUses(backup.workspace.uses(for: id), for: id)
            }
            updated.trash.append(contentsOf: backup.workspace.trash.filter { newIDs.contains($0.id) })
            let snippetIDs = Set(updated.snippets.map(\.id))
            let compositionIDs = Set(updated.compositions.map(\.id))
            updated.snippets.append(contentsOf: backup.workspace.snippets.filter { !snippetIDs.contains($0.id) })
            updated.compositions.append(contentsOf: backup.workspace.compositions.filter { !compositionIDs.contains($0.id) })
        }
        updated.history = (additions.map { $0.0 } + updated.history).sorted { $0.date > $1.date }
        guard commit(updated, adding: additions) else { throw ClipboardArchive.Error.unavailable }
        return (additions.count, skipped)
    }

    func seedPreview() {
        let examples: [(String, String, PasteMode, Bool)] = [
            ("https://developer.apple.com/design/human-interface-guidelines", "Safari", .stack, true),
            (L("preview.note"), L("preview.app.notes"), .stack, false),
            ("#D4652A", "Figma", .stack, false),
            ("alice.lin@company.com", L("preview.app.mail"), .classic, false),
            ("git status --short && swift build", L("preview.app.terminal"), .classic, false),
            ("138 0000 1234", L("preview.app.messages"), .stack, false)
        ]
        var updated = WorkspaceData()
        let now = Date()
        var additions = examples.enumerated().map { index, example in
            let payload = ClipboardPayload(text: example.0)
            return (Clip(payload: payload, source: example.1, date: now.addingTimeInterval(Double(-95 * index)),
                         sourceDevice: localDevice, copiedInMode: example.2, pinned: example.3 ? true : nil), payload)
        }
        if let png = Self.makePreviewArtworkPNG() {
            let payload = ClipboardPayload(items: [[.init(type: NSPasteboard.PasteboardType.png.rawValue, data: png)]])
            additions.insert((Clip(payload: payload, source: "Finder", bundle: "com.apple.finder",
                                   title: L("preview.designFile"), kind: .image, date: now.addingTimeInterval(-40),
                                   sourceDevice: localDevice, copiedInMode: .stack), payload), at: 1)
        }
        updated.history = additions.map { $0.0 }
        updated.stack = additions.filter { $0.0.copiedInMode == .stack }.reversed().map { $0.0.id }
        let name = Snippet(name: L("preview.snippet.contact"), kind: .text, value: L("preview.snippet.contactVal"))
        let phone = Snippet(name: L("preview.snippet.phone"), kind: .phone, value: "13800001234")
        let email = Snippet(name: L("preview.snippet.email"), kind: .email, value: "alice.lin@company.com")
        let address = Snippet(name: L("preview.snippet.address"), kind: .text, value: L("preview.snippet.addressVal"))
        updated.snippets = [name, phone, email, address]
        updated.compositions = [Composition(name: L("preview.combo.shipping"), components: [name.id, phone.id, email.id, address.id])]
        _ = commit(updated, adding: additions)
    }

    private static func makePreviewArtworkPNG() -> Data? {
        let width = 360, height = 240
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        defer { NSGraphicsContext.restoreGraphicsState() }
        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        let gradient = NSGradient(starting: NSColor(srgbRed: 1.0, green: 0.94, blue: 0.87, alpha: 1),
                                  ending: NSColor(srgbRed: 0.98, green: 0.82, blue: 0.70, alpha: 1))
        gradient?.draw(in: rect, angle: -35)
        // Soft decorative cards representing a clean design mockup
        NSColor(white: 1, alpha: 0.92).setFill()
        NSBezierPath(roundedRect: CGRect(x: 34, y: 42, width: 292, height: 156), xRadius: 22, yRadius: 22).fill()
        NSColor(srgbRed: 0.84, green: 0.40, blue: 0.17, alpha: 0.92).setFill()
        NSBezierPath(roundedRect: CGRect(x: 56, y: 122, width: 88, height: 52), xRadius: 12, yRadius: 12).fill()
        NSColor(srgbRed: 0.25, green: 0.52, blue: 0.95, alpha: 0.22).setFill()
        NSBezierPath(roundedRect: CGRect(x: 160, y: 152, width: 142, height: 18), xRadius: 9, yRadius: 9).fill()
        NSColor(white: 0.85, alpha: 1).setFill()
        NSBezierPath(roundedRect: CGRect(x: 160, y: 126, width: 102, height: 14), xRadius: 7, yRadius: 7).fill()
        NSBezierPath(roundedRect: CGRect(x: 56, y: 84, width: 246, height: 16), xRadius: 8, yRadius: 8).fill()
        NSBezierPath(roundedRect: CGRect(x: 56, y: 58, width: 184, height: 14), xRadius: 7, yRadius: 7).fill()
        return rep.representation(using: .png, properties: [:])
    }

    func notify(_ text: String, persistent: Bool = false) {
        messageWork?.cancel()
        message = text
        guard !persistent else { return }
        let work = DispatchWorkItem { [weak self] in self?.message = nil }
        messageWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.3, execute: work)
    }

    private var externalSource: String { NSWorkspace.shared.frontmostApplication?.localizedName ?? L("source.systemClipboard") }

    private func copy(_ payload: ClipboardPayload, title: String, kind: ClipboardKind) {
        captureIfChanged(source: externalSource)
        guard vaultAvailable else { notify(L("archive.error.unavailable")); return }
        let clip = Clip(payload: payload, source: L("app.name"), bundle: Bundle.main.bundleIdentifier,
                        title: title, kind: kind, sourceDevice: localDevice, copiedInMode: data.mode)
        var updated = data
        updated.history.insert(clip, at: 0)
        let lines = updated.mode == .stack ? lineEntries(payload, parent: clip) : []
        if !lines.isEmpty {
            insertOrdered(lines, into: &updated, respectOrder: true)
        } else if updated.mode == .stack, pendingMatch(clip.fingerprint) == nil {
            appendSingle(clip.id, into: &updated)
        }
        guard writeCopy(payload, preview: clip, animate: true) else { return }
        if commit(updated, adding: [(clip, payload)] + lines) {
            petActions.send(.write(max(1, lines.count)))
            notify(lines.isEmpty ? L("notify.copied") : L("notify.queuedLines", lines.count))
        }
    }

    private func writeCopy(_ payload: ClipboardPayload, preview clip: Clip, animate: Bool = false) -> Bool {
        guard payload.write(to: board) else {
            observedCount = board.changeCount
            notify(L("notify.writeClipboardFailed"))
            return false
        }
        manuallyStagedCount = nil
        overlayCount = nil
        observedCount = board.changeCount
        latestPayload = payload
        currentClip = clip
        bypassCurrent = false
        if data.mode == .classic {
            classicPayload = payload
            classicClip = clip
        }
        if animate { clipboardFeedback.send(.copy) }
        return true
    }

    private func writeRestoredClassic(_ payload: ClipboardPayload, preview clip: Clip?) -> Bool {
        guard payload.write(to: board) else {
            observedCount = board.changeCount
            return false
        }
        manuallyStagedCount = nil
        overlayCount = nil
        observedCount = board.changeCount
        latestPayload = payload
        currentClip = clip
        bypassCurrent = false
        return true
    }

    private func replaceClipboard(forPaste payload: ClipboardPayload) -> Bool {
        if overlayCount == nil, latestPayload == nil {
            switch ClipboardPayload.inspect(board) {
            case .payload(let original): latestPayload = original
            case .empty: latestPayload = ClipboardPayload(items: [])
            case .protected, .unavailable: return false
            }
        }
        if overlayCount == nil, latestPayload == payload { return true }
        guard observedCount == board.changeCount else { return false }
        guard payload.write(to: board) else {
            overlayCount = board.changeCount
            restoreClipboard()
            notify(L("notify.writeClipboardFailed"))
            return false
        }
        observedCount = board.changeCount
        overlayCount = observedCount
        return true
    }

    private func fingerprint(for id: UUID, clip: Clip? = nil) -> String? {
        if let key = (clip ?? data.history.first(where: { $0.id == id }))?.fingerprint { return key }
        if let key = legacyFingerprints[id] { return key }
        guard let payload = try? storage?.payload(id) else { return nil }
        let key = payload.contentFingerprint
        legacyFingerprints[id] = key
        return key
    }

    private func pendingMatch(_ fingerprint: String?, excluding excluded: UUID? = nil) -> UUID? {
        guard let fingerprint, !data.stack.isEmpty else { return nil }
        let entries = Dictionary(uniqueKeysWithValues: data.history.map { ($0.id, $0) })
        return data.stack.reversed().first { $0 != excluded && self.fingerprint(for: $0, clip: entries[$0]) == fingerprint }
    }

    private func fetch(_ id: UUID) -> ClipboardPayload? {
        do { return try storage?.payload(id) }
        catch { notify(L("notify.readClipFailed")); return nil }
    }

    @discardableResult
    private func commit(_ updated: WorkspaceData, adding additions: [(Clip, ClipboardPayload)] = []) -> Bool {
        guard vaultAvailable, let storage else { return false }
        var written: [UUID] = []
        do {
            for (clip, payload) in additions {
                try storage.savePayload(payload, id: clip.id)
                written.append(clip.id)
            }
            try storage.save(updated)
            data = updated
            writePending = false
            return true
        } catch {
            written.forEach { storage.removePayload($0) }
            notify(L("notify.saveChangesFailed"), persistent: true)
            return false
        }
    }
}
