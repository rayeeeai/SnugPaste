import AppKit
import ApplicationServices
import Carbon.HIToolbox

struct KeyboardStatus: Equatable {
    var accessibility = false
    var listening = false
    var tap = false
    var secureInput = false
    var sawPaste = false
}

enum GlobalShortcutAction: Equatable {
    case togglePopover, toggleMode, undoPop
}

@MainActor
final class PasteKeyboard {
    private static let postedPaste: Int64 = 0x574F4F4C
    private let model: ClipboardModel
    var onGlobalShortcut: ((GlobalShortcutAction) -> Void)?
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var consumedKey: CGKeyCode?
    private var sawPaste = false

    init(model: ClipboardModel) { self.model = model }

    func refresh() {
        let trusted = AXIsProcessTrusted()
        let listening = CGPreflightListenEventAccess()
        if let tap, !CFMachPortIsValid(tap) { stop() }
        if trusted || listening {
            if tap == nil { installTap() }
            if let tap, !CGEvent.tapIsEnabled(tap: tap) { CGEvent.tapEnable(tap: tap, enable: true) }
        } else { stop() }
        model.setKeyboardStatus(KeyboardStatus(accessibility: trusted, listening: listening,
            tap: tap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false,
            secureInput: IsSecureEventInputEnabled(), sawPaste: sawPaste))
    }

    private func installTap() {
        let mask: CGEventMask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue)
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                         options: .defaultTap, eventsOfInterest: mask,
                                         callback: { _, type, event, context in
            guard let context else { return Unmanaged.passUnretained(event) }
            return MainActor.assumeIsolated {
                Unmanaged<PasteKeyboard>.fromOpaque(context).takeUnretainedValue().handle(type, event: event)
            }
        }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        openPrivacy("Privacy_Accessibility")
    }

    func requestInputMonitoring() {
        _ = CGRequestListenEventAccess()
        openPrivacy("Privacy_ListenEvent")
    }

    func openPrivacy(_ section: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(section)") {
            NSWorkspace.shared.open(url)
        }
    }

    func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        source = nil
        tap = nil
        consumedKey = nil
    }

    private func handle(_ type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            consumedKey = nil
            DispatchQueue.main.async { [weak self] in self?.refresh() }
            return Unmanaged.passUnretained(event)
        }
        if event.getIntegerValueField(.eventSourceUserData) == Self.postedPaste {
            return Unmanaged.passUnretained(event)
        }
        let key = CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode))
        if type == .keyUp, key == consumedKey { consumedKey = nil }
        guard type == .keyDown else { return Unmanaged.passUnretained(event) }

        let repeating = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
        if let action = Self.globalAction(for: event, preferences: model.displayPreferences) {
            if !repeating {
                DispatchQueue.main.async { [weak self] in self?.onGlobalShortcut?(action) }
            }
            return nil
        }

        guard let shortcut = Self.commandKey(event),
              let app = NSWorkspace.shared.frontmostApplication else { return Unmanaged.passUnretained(event) }

        if shortcut == "c" || shortcut == "x" {
            let name = app.localizedName ?? "系统剪贴板"
            let bundle = app.bundleIdentifier
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.045) { [weak model] in
                model?.captureIfChanged(source: name, bundle: bundle)
            }
        }
        guard shortcut == "v", app.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
            return Unmanaged.passUnretained(event)
        }
        if !sawPaste {
            sawPaste = true
            DispatchQueue.main.async { [weak self] in self?.refresh() }
        }
        guard !(NSApp.keyWindow is StatusPanel) && !(NSApp.keyWindow is QuickLookPanel) else {
            return Unmanaged.passUnretained(event)
        }
        if model.data.mode == .classic {
            if !repeating && !model.clipboardDenied { model.clipboardFeedback.send(.paste) }
            return Unmanaged.passUnretained(event)
        }
        if repeating {
            return consumedKey == key ? nil : Unmanaged.passUnretained(event)
        }
        consumedKey = nil
        let decision = model.preparePaste(source: app.localizedName ?? "系统剪贴板", bundle: app.bundleIdentifier)
        if decision != .system { consumedKey = key }
        return decision == .blocked ? nil : Unmanaged.passUnretained(event)
    }

    func postDirectPaste(to pid: pid_t) -> Bool {
        guard !IsSecureEventInputEnabled(),
              let source = CGEventSource(stateID: .privateState),
              let down = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false) else { return false }
        for event in [down, up] {
            event.flags = .maskCommand
            event.setIntegerValueField(.eventSourceUserData, value: Self.postedPaste)
            event.postToPid(pid)
        }
        return true
    }

    static func globalAction(for event: CGEvent, preferences: DisplayPreferences) -> GlobalShortcutAction? {
        guard preferences.globalShortcutsEnabled else { return nil }
        let modifiers = event.flags.intersection([.maskCommand, .maskShift, .maskAlternate, .maskControl])
        let keyCode = CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode))
        if let expectedKey = preferences.popoverShortcut.keyCode,
           let expectedFlags = preferences.popoverShortcut.flags,
           keyCode == expectedKey, modifiers == expectedFlags {
            return .togglePopover
        }
        if let expectedKey = preferences.modeShortcut.keyCode,
           let expectedFlags = preferences.modeShortcut.flags,
           keyCode == expectedKey, modifiers == expectedFlags {
            return .toggleMode
        }
        if preferences.undoShortcutEnabled,
           keyCode == CGKeyCode(kVK_ANSI_Z), modifiers == [.maskControl, .maskAlternate] {
            return .undoPop
        }
        return nil
    }

    static func commandKey(_ event: CGEvent) -> String? {
        let modifiers = event.flags.intersection([.maskCommand, .maskShift, .maskAlternate, .maskControl])
        guard modifiers == .maskCommand else { return nil }
        let keyEvent = NSEvent(cgEvent: event)
        let characters = [keyEvent?.characters, keyEvent?.charactersIgnoringModifiers].compactMap { $0?.lowercased() }
        if let character = characters.first(where: { $0.utf8.count == 1 && $0.utf8.first.map { (97...122).contains($0) } == true }) {
            return character
        }
        switch Int(event.getIntegerValueField(.keyboardEventKeycode)) {
        case kVK_ANSI_V: return "v"
        case kVK_ANSI_C: return "c"
        case kVK_ANSI_X: return "x"
        default: return nil
        }
    }
}
