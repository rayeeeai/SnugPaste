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

enum PasteTargetVerdict: Equatable {
    case editable
    case notEditable
    case unknown
}

struct PasteContentCapabilities: Equatable {
    var kind: ClipboardKind
    var hasFileURLs: Bool = false
    var hasImageData: Bool = false
    var hasTextData: Bool = false

    var isCustomAppObject: Bool {
        kind == .other && !hasFileURLs && !hasImageData && !hasTextData
    }

    static func from(clip: Clip?, payload: ClipboardPayload?) -> PasteContentCapabilities {
        let kind = clip?.displayKind ?? payload?.detectedKind ?? .text
        let files = payload?.files ?? []
        let hasFileURLs = !files.isEmpty || kind == .file
        let hasImageData = (payload?.hasImageRepresentation ?? false) || kind == .image || files.contains(where: ClipboardPayload.isImageFile)
        let hasTextData = (payload?.hasTextRepresentation ?? false)
            || [.text, .link, .email, .code, .color, .phone, .identity, .bank].contains(kind)
        return PasteContentCapabilities(kind: kind, hasFileURLs: hasFileURLs,
                                        hasImageData: hasImageData, hasTextData: hasTextData)
    }
}

struct PasteTargetSnapshot: Equatable {
    var bundleID: String?
    var content: PasteContentCapabilities
    var accessibilityTrusted: Bool
    var hasFocusedWindow: Bool
    var focusedElementError: AXError
    var role: String?
    var subrole: String?
    var isEnabled: Bool?
    var isValueSettable: Bool
    var isSelectedTextSettable: Bool
    var hasInsertionPoint: Bool
    var isAXEditable: Bool?
    var hasEditableAncestor: Bool
    var webAreaURL: String?
    var justPrimedManualAX: Bool
}

enum PasteTargetInspector {
    private static let ipcTimeout: Float = 0.05
    private static let manualAXAttribute = "AXManualAccessibility" as CFString
    private static let editableAttribute = "AXEditable" as CFString
    private static let editableAncestorAttribute = "AXEditableAncestor" as CFString
    private static let insertionPointAttribute = "AXInsertionPointLineNumber" as CFString

    private static let directTextRoles: Set<String> = [
        kAXTextFieldRole as String,
        "AXSearchField",
        kAXComboBoxRole as String,
        "AXDateField"
    ]

    private static let nonTextValueControls: Set<String> = [
        kAXCheckBoxRole as String,
        kAXRadioButtonRole as String,
        kAXSliderRole as String,
        kAXIncrementorRole as String,
        kAXScrollBarRole as String,
        kAXSplitterRole as String,
        kAXPopUpButtonRole as String,
        kAXMenuButtonRole as String,
        kAXColorWellRole as String,
        kAXDisclosureTriangleRole as String,
        "AXSwitch",
        kAXValueIndicatorRole as String,
        kAXBusyIndicatorRole as String,
        kAXProgressIndicatorRole as String,
        kAXRelevanceIndicatorRole as String,
        kAXLevelIndicatorRole as String,
        "AXRatingIndicator"
    ]

    private static let chromeControlRoles: Set<String> = [
        kAXButtonRole as String,
        kAXCheckBoxRole as String,
        kAXRadioButtonRole as String,
        kAXPopUpButtonRole as String,
        kAXMenuButtonRole as String,
        kAXMenuRole as String,
        kAXMenuItemRole as String,
        kAXMenuBarRole as String,
        kAXMenuBarItemRole as String,
        kAXToolbarRole as String,
        "AXTab",
        kAXTabGroupRole as String,
        kAXSliderRole as String,
        kAXIncrementorRole as String,
        kAXDisclosureTriangleRole as String,
        kAXScrollBarRole as String,
        "AXLink",
        kAXHelpTagRole as String
    ]

    private static let treeOrFolderRoles: Set<String> = [
        kAXOutlineRole as String,
        "AXTree",
        kAXListRole as String,
        kAXBrowserRole as String,
        kAXTableRole as String,
        kAXRowRole as String,
        kAXScrollAreaRole as String,
        kAXGroupRole as String
    ]

    private static let browserBundleIDs: Set<String> = [
        "com.apple.Safari",
        "com.apple.SafariTechnologyPreview",
        "com.google.Chrome",
        "com.google.Chrome.canary",
        "com.google.Chrome.beta",
        "com.microsoft.edgemac",
        "com.brave.Browser",
        "company.thebrowser.Browser",
        "org.mozilla.firefox",
        "com.vivaldi.Vivaldi",
        "com.operasoftware.Opera",
        "com.kagi.kagimacOS",
        "app.zen-browser.zen"
    ]

    private static let thirdPartyFileManagerPrefixes: [String] = [
        "com.cocoatech.PathFinder",
        "com.binarynights.ForkLift",
        "com.qspace.",
        "com.eltima.cmd1",
        "net.sourceforge.mucommander",
        "com.bloomapp."
    ]

    private static let ideOrWorkspacePrefixes: [String] = [
        "com.apple.dt.Xcode",
        "com.microsoft.VSCode",
        "com.todesktop.230313mzl4w4u92", // Cursor
        "com.jetbrains.",
        "md.obsidian",
        "dev.zed."
    ]

    private static let chatOrMessagingBundleIDs: Set<String> = [
        "com.tencent.xinWeChat",
        "com.tencent.qq",
        "com.tinyspeck.slackmacgap",
        "com.hnc.Discord",
        "ru.keepcoder.Telegram",
        "org.telegram.desktop",
        "net.whatsapp.WhatsApp",
        "com.electron.lark",
        "com.bytedance.feishu",
        "com.alibaba.DingTalkMac",
        "com.apple.MobileSMS"
    ]

    private static let mediaLibraryPrefixes: [String] = [
        "com.apple.Photos",
        "com.apple.Preview",
        "tw.ogdesign.eagle",
        "com.adobe.Lightroom",
        "pl.maketheweb.cleanshotx",
        "com.pixpin.",
        "com.snipaste."
    ]

    private static let terminalBundleIDs: Set<String> = [
        "com.apple.Terminal",
        "com.googlecode.iterm2",
        "dev.warp.Warp-Stable",
        "dev.warp.Warp",
        "com.mitchellh.ghostty",
        "org.alacritty",
        "io.alacritty",
        "net.kovidgoyal.kitty",
        "com.github.wez.wezterm",
        "co.zeit.hyper",
        "org.tabby",
        "com.raphaelamorim.rio",
        "com.panic.Prompt3",
        "com.termius-dmg.mac"
    ]

    private static let spreadsheetBundleIDs: Set<String> = [
        "com.microsoft.Excel",
        "com.apple.iWork.Numbers",
        "org.libreoffice.script"
    ]

    private static let canvasExactBundleIDs: Set<String> = [
        "com.apple.iWork.Keynote",
        "com.apple.iWork.Pages",
        "com.apple.freeform",
        "com.apple.FinalCut",
        "com.microsoft.Powerpoint",
        "com.figma.Desktop",
        "com.bohemiancoding.sketch3",
        "com.adobe.Photoshop",
        "com.adobe.illustrator",
        "com.adobe.InDesign",
        "com.adobe.AfterEffects",
        "com.adobe.PremierePro",
        "com.canva.CanvaDesktop",
        "com.blackmagic-design.DaVinciResolve",
        "org.blenderfoundation.blender"
    ]

    private static let canvasBundlePrefixes: [String] = [
        "com.seriflabs.affinity",
        "com.pixelmatorteam.pixelmator",
        "com.mindnode.",
        "org.xmind.",
        "net.xmind.",
        "com.omnigroup.OmniGraffle"
    ]

    private static let remoteOrVMBundlePrefixes: [String] = [
        "com.apple.ScreenSharing",
        "com.microsoft.rdc.",
        "com.parallels.desktop.",
        "com.vmware.fusion",
        "com.utmapp.UTM",
        "com.realvnc.",
        "com.teamviewer.",
        "com.rustdesk.",
        "com.todesk.",
        "com.oray.sunlogin.",
        "com.anydesk.",
        "com.moonlight-stream.",
        "com.parsec."
    ]

    private static let webCanvasHostFragments: [String] = [
        "figma.com",
        "canva.com",
        "miro.com",
        "excalidraw.com",
        "tldraw.com",
        "whimsical.com",
        "lucid.app",
        "photopea.com",
        "airtable.com",
        "kdocs.cn",
        "office.com",
        "docs.google.com/spreadsheets",
        "docs.google.com/presentation",
        "feishu.cn/sheets",
        "larksuite.com/sheets"
    ]

    private static let webMediaUploadHostFragments: [String] = [
        "github.com",
        "chatgpt.com",
        "chat.openai.com",
        "claude.ai",
        "gemini.google.com",
        "notion.so",
        "mail.google.com",
        "linear.app",
        "feishu.cn",
        "larksuite.com",
        "docs.google.com",
        "slack.com",
        "discord.com",
        "x.com",
        "twitter.com",
        "imgur.com",
        "yuque.com",
        "wolai.com",
        "flowus.cn",
        "trello.com",
        "atlassian.net"
    ]

    static func primeManualAccessibility(pid: pid_t) {
        guard AXIsProcessTrusted() else { return }
        let appElement = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(appElement, ipcTimeout)
        _ = AXUIElementSetAttributeValue(appElement, manualAXAttribute, kCFBooleanTrue)
    }

    static func captureSnapshot(for app: NSRunningApplication, content: PasteContentCapabilities,
                                justPrimedManualAX: Bool) -> PasteTargetSnapshot {
        let trusted = AXIsProcessTrusted()
        guard trusted else {
            return PasteTargetSnapshot(
                bundleID: app.bundleIdentifier, content: content, accessibilityTrusted: false,
                hasFocusedWindow: false, focusedElementError: .apiDisabled,
                role: nil, subrole: nil, isEnabled: nil, isValueSettable: false,
                isSelectedTextSettable: false, hasInsertionPoint: false,
                isAXEditable: nil, hasEditableAncestor: false, webAreaURL: nil,
                justPrimedManualAX: justPrimedManualAX
            )
        }

        let ownPID = ProcessInfo.processInfo.processIdentifier
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, ipcTimeout)

        var focusedRef: CFTypeRef?
        var focusedError = AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focusedRef)
        var targetPID = app.processIdentifier
        var targetBundleID = app.bundleIdentifier

        if focusedError == .success, let ref = focusedRef, CFGetTypeID(ref) == AXUIElementGetTypeID() {
            let element = ref as! AXUIElement
            var ownerPID: pid_t = 0
            if AXUIElementGetPid(element, &ownerPID) == .success, ownerPID > 0 {
                if ownerPID == ownPID {
                    focusedRef = nil
                    focusedError = .noValue
                } else if ownerPID != app.processIdentifier {
                    targetPID = ownerPID
                    targetBundleID = NSRunningApplication(processIdentifier: ownerPID)?.bundleIdentifier ?? targetBundleID
                }
            }
        } else if focusedError == .success {
            focusedRef = nil
            focusedError = .noValue
        }

        let appElement = AXUIElementCreateApplication(targetPID)
        AXUIElementSetMessagingTimeout(appElement, ipcTimeout)

        if focusedRef == nil {
            focusedError = AXUIElementCopyAttributeValue(appElement, kAXFocusedUIElementAttribute as CFString, &focusedRef)
        }

        let hasFocusedWindow = hasWindow(appElement)

        guard focusedError == .success, let ref = focusedRef, CFGetTypeID(ref) == AXUIElementGetTypeID() else {
            return PasteTargetSnapshot(
                bundleID: targetBundleID, content: content, accessibilityTrusted: true,
                hasFocusedWindow: hasFocusedWindow, focusedElementError: focusedError,
                role: nil, subrole: nil, isEnabled: nil, isValueSettable: false,
                isSelectedTextSettable: false, hasInsertionPoint: false,
                isAXEditable: nil, hasEditableAncestor: false, webAreaURL: nil,
                justPrimedManualAX: justPrimedManualAX
            )
        }

        let focused = ref as! AXUIElement
        AXUIElementSetMessagingTimeout(focused, ipcTimeout)

        let role = axString(focused, kAXRoleAttribute as CFString)
        let subrole = axString(focused, kAXSubroleAttribute as CFString)
        let isEnabled = axBool(focused, kAXEnabledAttribute as CFString)
        let isValueSettable = axIsSettable(focused, kAXValueAttribute as CFString)
        let isSelectedTextSettable = axIsSettable(focused, kAXSelectedTextAttribute as CFString)
        let hasInsertionPoint = axHasValue(focused, insertionPointAttribute)
        let isAXEditable = axBool(focused, editableAttribute)
        var hasEditableAncestor = axHasValue(focused, editableAncestorAttribute)
        var webAreaURL = role == "AXWebArea" ? axURLString(focused) : nil

        if !hasEditableAncestor || webAreaURL == nil {
            var cursor = focused
            for _ in 0..<5 {
                var parentRef: CFTypeRef?
                guard AXUIElementCopyAttributeValue(cursor, kAXParentAttribute as CFString, &parentRef) == .success,
                      let parentRef, CFGetTypeID(parentRef) == AXUIElementGetTypeID() else { break }
                let parent = parentRef as! AXUIElement
                AXUIElementSetMessagingTimeout(parent, ipcTimeout)
                if !hasEditableAncestor {
                    if axBool(parent, editableAttribute) == true
                        || axIsSettable(parent, kAXSelectedTextAttribute as CFString)
                        || axHasValue(parent, editableAncestorAttribute) {
                        hasEditableAncestor = true
                    }
                }
                if webAreaURL == nil, axString(parent, kAXRoleAttribute as CFString) == "AXWebArea" {
                    webAreaURL = axURLString(parent)
                }
                if hasEditableAncestor && webAreaURL != nil { break }
                cursor = parent
            }
        }

        return PasteTargetSnapshot(
            bundleID: targetBundleID, content: content, accessibilityTrusted: true,
            hasFocusedWindow: hasFocusedWindow, focusedElementError: .success,
            role: role, subrole: subrole, isEnabled: isEnabled,
            isValueSettable: isValueSettable, isSelectedTextSettable: isSelectedTextSettable,
            hasInsertionPoint: hasInsertionPoint, isAXEditable: isAXEditable,
            hasEditableAncestor: hasEditableAncestor, webAreaURL: webAreaURL,
            justPrimedManualAX: justPrimedManualAX
        )
    }

    static func evaluate(_ snapshot: PasteTargetSnapshot) -> PasteTargetVerdict {
        guard snapshot.accessibilityTrusted else { return .unknown }

        switch snapshot.focusedElementError {
        case .success, .noValue:
            break
        default:
            // IPC failure, timeout, unsupported AX server, or disabled API: fail open so we never break custom apps.
            return .unknown
        }

        if snapshot.isEnabled == false {
            return .notEditable
        }

        // 1. Confirmed editable text cursor or layout canvas (works everywhere, including floating Spotlight/Raycast panels)
        if isConfirmedTextEditable(snapshot) {
            return .editable
        }

        // 2. Non-editable UI chrome (buttons, menus, toolbars, sliders, links) never accept paste in any app
        if let role = snapshot.role, chromeControlRoles.contains(role) {
            return .notEditable
        }

        // 3. Native macOS image well (e.g., Finder Get Info icon well, Contacts avatar well) accepts image paste
        if snapshot.role == (kAXImageRole as String), snapshot.content.hasImageData,
           !(snapshot.bundleID.map(browserBundleIDs.contains) ?? false) {
            return .editable
        }

        // 4. Finder (Desktop may have hasFocusedWindow == false; accepts ANY clip carrying file URLs, including image files!)
        if snapshot.bundleID == "com.apple.finder" {
            return snapshot.content.hasFileURLs ? .editable : .notEditable
        }

        guard snapshot.hasFocusedWindow else {
            return .notEditable
        }

        let content = snapshot.content

        // 5. App-specific structured non-text objects (e.g., Calendar events, vector layers, timeline clips)
        if content.isCustomAppObject {
            return .editable
        }

        if let bundle = snapshot.bundleID {
            // 6. Remote Desktop / Virtual Machines (guest OS owns cursor and accepts all clipboard types)
            if remoteOrVMBundlePrefixes.contains(where: { bundle.hasPrefix($0) }) {
                return .editable
            }

            // 7. Terminal emulators accept text & file paths (NOT raw image bytes without file URLs)
            if terminalBundleIDs.contains(bundle) {
                return (content.hasTextData || content.hasFileURLs) ? .editable : .notEditable
            }

            // 8. Spreadsheets & Canvas / Design / Slide / Video / Mind-Map apps accept all content types on active canvas
            if spreadsheetBundleIDs.contains(bundle)
                || canvasExactBundleIDs.contains(bundle)
                || canvasBundlePrefixes.contains(where: { bundle.hasPrefix($0) }) {
                return .editable
            }

            // 9. Third-party file managers accept files AND raw image paste-to-file
            if thirdPartyFileManagerPrefixes.contains(where: { bundle.hasPrefix($0) }) {
                return (content.hasFileURLs || content.hasImageData) ? .editable : .notEditable
            }

            // 10. IDE & Knowledge workspace sidebars/file trees accept file & image drops via Cmd+V (block plain text!)
            if ideOrWorkspacePrefixes.contains(where: { bundle.hasPrefix($0) }),
               let role = snapshot.role, treeOrFolderRoles.contains(role) {
                return (content.hasFileURLs || content.hasImageData) ? .editable : .notEditable
            }

            // 11. Chat / IM apps handle window-level image/file attachment paste even outside the text box (block plain text!)
            if chatOrMessagingBundleIDs.contains(bundle) {
                return (content.hasFileURLs || content.hasImageData) ? .editable : .notEditable
            }

            // 12. Photos, Preview & visual asset managers accept images/files directly onto canvas/library (block plain text!)
            if mediaLibraryPrefixes.contains(where: { bundle.hasPrefix($0) }) {
                return (content.hasFileURLs || content.hasImageData) ? .editable : .notEditable
            }
        }

        // 13. Browser web apps: canvas/sheet hosts accept everything; upload/collab hosts accept images & files
        if let url = snapshot.webAreaURL?.lowercased() {
            if webCanvasHostFragments.contains(where: { url.contains($0) }) {
                return .editable
            }
            if (content.hasImageData || content.hasFileURLs),
               webMediaUploadHostFragments.contains(where: { url.contains($0) }) {
                return .editable
            }
        }

        // 14. Newly activated Electron/Chromium grace window while AX tree initializes
        if snapshot.justPrimedManualAX,
           snapshot.role == nil || snapshot.role == (kAXWindowRole as String) || snapshot.role == (kAXApplicationRole as String) {
            return .unknown
        }

        return .notEditable
    }

    private static func isConfirmedTextEditable(_ snapshot: PasteTargetSnapshot) -> Bool {
        if snapshot.isEnabled == false || snapshot.isAXEditable == false { return false }
        if snapshot.isSelectedTextSettable { return true }
        if snapshot.isAXEditable == true || snapshot.hasEditableAncestor { return true }
        if snapshot.isValueSettable, let role = snapshot.role, !nonTextValueControls.contains(role) {
            return true
        }
        guard let role = snapshot.role else { return false }
        if directTextRoles.contains(role) { return true }
        if role == (kAXLayoutAreaRole as String) { return true }
        if role == (kAXTextAreaRole as String) {
            if snapshot.hasInsertionPoint { return true }
            if let bundle = snapshot.bundleID, browserBundleIDs.contains(bundle) {
                return false
            }
            return true
        }
        return false
    }

    private static func hasWindow(_ appElement: AXUIElement) -> Bool {
        var windowRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &windowRef) == .success,
           windowRef != nil {
            return true
        }
        windowRef = nil
        if AXUIElementCopyAttributeValue(appElement, kAXMainWindowAttribute as CFString, &windowRef) == .success,
           windowRef != nil {
            return true
        }
        return false
    }

    private static func axString(_ element: AXUIElement, _ attribute: CFString) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &value) == .success else { return nil }
        return value as? String
    }

    private static func axBool(_ element: AXUIElement, _ attribute: CFString) -> Bool? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &value) == .success else { return nil }
        return value as? Bool
    }

    private static func axHasValue(_ element: AXUIElement, _ attribute: CFString) -> Bool {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute, &value) == .success && value != nil
    }

    private static func axIsSettable(_ element: AXUIElement, _ attribute: CFString) -> Bool {
        var settable = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(element, attribute, &settable) == .success && settable.boolValue
    }

    private static func axURLString(_ element: AXUIElement) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXURLAttribute as CFString, &value) == .success,
              let value else { return nil }
        if let url = value as? URL { return url.absoluteString }
        if let str = value as? String { return str }
        return nil
    }
}

@MainActor
final class PasteKeyboard {
    private static let postedPaste: Int64 = 0x574F4F4C
    private let model: ClipboardModel
    var onGlobalShortcut: ((GlobalShortcutAction) -> Void)?
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var activationObserver: NSObjectProtocol?
    private var primedManualAX: [pid_t: TimeInterval] = [:]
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
        if trusted {
            installActivationObserverIfNeeded()
            if let front = NSWorkspace.shared.frontmostApplication,
               front.processIdentifier != ProcessInfo.processInfo.processIdentifier {
                primeManualAXIfNeeded(pid: front.processIdentifier)
            }
        }
        model.setKeyboardStatus(KeyboardStatus(accessibility: trusted, listening: listening,
            tap: tap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false,
            secureInput: IsSecureEventInputEnabled(), sawPaste: sawPaste))
    }

    private func installActivationObserverIfNeeded() {
        guard activationObserver == nil else { return }
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let pid = app?.processIdentifier ?? 0
            guard pid > 0, pid != ProcessInfo.processInfo.processIdentifier else { return }
            MainActor.assumeIsolated { _ = self?.primeManualAXIfNeeded(pid: pid) }
        }
    }

    @discardableResult
    private func primeManualAXIfNeeded(pid: pid_t) -> Bool {
        let now = ProcessInfo.processInfo.systemUptime
        if let primedAt = primedManualAX[pid] {
            return (now - primedAt) < 0.25
        }
        if primedManualAX.count > 64 { primedManualAX.removeAll() }
        primedManualAX[pid] = now
        PasteTargetInspector.primeManualAccessibility(pid: pid)
        return true
    }

    private func inspectPasteTarget(app: NSRunningApplication, content: PasteContentCapabilities) -> PasteTargetVerdict {
        let justPrimed = AXIsProcessTrusted() ? primeManualAXIfNeeded(pid: app.processIdentifier) : false
        let snapshot = PasteTargetInspector.captureSnapshot(for: app, content: content,
                                                            justPrimedManualAX: justPrimed)
        return PasteTargetInspector.evaluate(snapshot)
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
        if let activationObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(activationObserver)
            self.activationObserver = nil
        }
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
            let name = app.localizedName ?? L("source.systemClipboard")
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
        let decision = model.preparePaste(
            source: app.localizedName ?? L("source.systemClipboard"),
            bundle: app.bundleIdentifier,
            targetVerdict: { [weak self] content in
                self?.inspectPasteTarget(app: app, content: content) ?? .unknown
            }
        )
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
