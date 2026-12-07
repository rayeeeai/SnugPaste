import AppKit
import ApplicationServices
import Combine
import SwiftUI
import UniformTypeIdentifiers

@main
struct StackPasteApp {
    @MainActor
    static func main() {
        if CommandLine.arguments.contains("--self-check") {
            SelfCheck.run()
            return
        }
        let application = NSApplication.shared
        let isPreview = CommandLine.arguments.contains("--preview")
        let delegate = AppDelegate(preview: isPreview)
        application.delegate = delegate
        application.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { application.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let model: ClipboardModel
    private let keyboard: PasteKeyboard
    private let navigation = WorkspaceNavigation()
    private let panelInteraction = HistoryInteraction()
    private let workspaceInteraction = HistoryInteraction()
    private var historyKeyMonitor: Any?
    private var lastPasteTarget: NSRunningApplication?
    private var pasteRequest = UUID()
    private var statusPanel: StatusPanel?
    private var quickLookPanel: QuickLookPanel?
    private var hudPanel: ModeHUDPanel?
    private var hudDismissWork: DispatchWorkItem?
    private var outsideMonitor: Any?
    private var localMonitor: Any?
    private var statusItem: NSStatusItem?
    private var pendingStatusOpen: DispatchWorkItem?
    private var timers: [Timer] = []
    private var subscriptions: Set<AnyCancellable> = []
    private var menuAnimation: Timer?
    private var window: NSWindow?
    private var petPanel: PetPanel?

    init(preview: Bool) {
        if preview {
            // Use the live system pasteboard with in-memory storage so preview mode lets users
            // genuinely test real Cmd+C / Cmd+V without touching their encrypted Vault on disk.
            model = ClipboardModel(board: .general, preview: true, storage: MemoryStorage())
            model.seedPreview()
        } else {
            model = ClipboardModel()
        }
        keyboard = PasteKeyboard(model: model)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMenus()
        keyboard.onGlobalShortcut = { [weak self] action in
            self?.handleGlobalShortcut(action)
        }
        historyKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyDown]) { [weak self] event in
            guard let self else { return event }
            return self.handleHistoryKey(event)
        }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.target = self
            button.action = #selector(statusClicked)
            button.sendAction(on: [.leftMouseUp])
            button.imagePosition = .imageLeading
            button.setAccessibilityLabel("贴贴剪贴板")
            let input = StatusItemInput(frame: button.bounds)
            input.autoresizingMask = [.width, .height]
            input.primaryClick = { [weak self] in self?.statusClicked() }
            input.optionClick = { [weak self] in self?.toggleModeFromGesture() }
            input.contextMenu = { [weak self] in self?.statusContextMenu() }
            button.addSubview(input)
        }
        statusItem = item

        Publishers.CombineLatest4(
            model.$data.map(\.mode).removeDuplicates(),
            model.$data.map { $0.stack.count }.removeDuplicates(),
            model.$displayPreferences.map(\.showStackCountInMenuBar).removeDuplicates(),
            model.$displayPreferences.map(\.menuBarIconStyle).removeDuplicates()
        ).sink { [weak self] mode, count, showCount, iconStyle in
            self?.menuAnimation?.invalidate()
            self?.drawMenu(mode: mode, stackCount: count, showCount: showCount, style: iconStyle)
        }.store(in: &subscriptions)

        model.$data.map(\.desktopPet).removeDuplicates().sink { [weak self] show in self?.showPet(show) }
            .store(in: &subscriptions)
        model.$petScale.removeDuplicates().sink { [weak self] scale in
            DispatchQueue.main.async { self?.resizePet(scale) }
        }.store(in: &subscriptions)
        model.$displayPreferences.map(\.petPlacement).removeDuplicates().sink { [weak self] in self?.placePet($0) }
            .store(in: &subscriptions)
        model.clipboardFeedback.sink { [weak self] action in
            DispatchQueue.main.async { self?.animateMenu(action) }
        }.store(in: &subscriptions)
        model.hudNotices.sink { [weak self] notice in
            self?.showHUD(notice)
        }.store(in: &subscriptions)
        panelInteraction.$preview.sink { [weak self] clip in
            self?.syncPopoverQuickLook(clip)
        }.store(in: &subscriptions)

        keyboard.refresh()
        addTimer(every: 0.14) { [weak self] in self?.capture() }
        addTimer(every: 1.5) { [weak self] in self?.keyboard.refresh() }
        addTimer(every: 600) { [weak self] in _ = self?.model.purgeExpiredTrash() }
        waitForStatusAnchor()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        waitForStatusAnchor()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let historyKeyMonitor { NSEvent.removeMonitor(historyKeyMonitor) }
        pendingStatusOpen?.cancel()
        hudDismissWork?.cancel()
        menuAnimation?.invalidate()
        closeStatusPanel()
        hudPanel?.orderOut(nil)
        petPanel?.controls.dismiss()
        timers.forEach { $0.invalidate() }
        keyboard.stop()
        model.flushPendingChanges()
        model.restoreClipboard()
        if model.board !== NSPasteboard.general { model.board.releaseGlobally() }
    }

    private func addTimer(every interval: TimeInterval, action: @escaping @MainActor () -> Void) {
        let timer = Timer(timeInterval: interval, repeats: true) { _ in MainActor.assumeIsolated { action() } }
        timers.append(timer)
        RunLoop.main.add(timer, forMode: .common)
    }

    private func capture() {
        let app = NSWorkspace.shared.frontmostApplication
        model.captureIfChanged(source: app?.localizedName ?? "系统剪贴板", bundle: app?.bundleIdentifier)
    }

    private func handleGlobalShortcut(_ action: GlobalShortcutAction) {
        switch action {
        case .togglePopover:
            statusClicked()
        case .toggleMode:
            toggleModeFromGesture()
        case .undoPop:
            model.undoPop(announce: true)
        }
    }

    private func toggleModeFromGesture() {
        closeStatusPanel()
        let next: PasteMode = model.data.mode == .stack ? .classic : .stack
        model.setMode(next, announce: true)
    }

    private func drawMenu(mode: PasteMode, stackCount: Int? = nil, showCount: Bool? = nil,
                          style: MenuBarIconStyle? = nil, clockwise angle: Int = 0) {
        guard let item = statusItem, let button = item.button else { return }
        let count = stackCount ?? model.data.stack.count
        let activeStyle = style ?? model.displayPreferences.menuBarIconStyle
        let shouldShowBadge = (showCount ?? model.displayPreferences.showStackCountInMenuBar) && mode == .stack && count > 0
        button.image = MenuArtwork.image(mode, style: activeStyle, clockwise: angle)
        if shouldShowBadge {
            let font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
            let attrs: [NSAttributedString.Key: Any] = [.font: font]
            button.attributedTitle = NSAttributedString(string: " \(count)", attributes: attrs)
            item.length = NSStatusItem.variableLength
        } else {
            button.title = ""
            item.length = NSStatusItem.squareLength
        }
        button.toolTip = mode == .stack
            ? "贴贴 · 栈模式（\(count) 项待粘贴 · 按住 ⌥ 点击切换模式）"
            : "贴贴 · 传统模式（按住 ⌥ 点击切换模式）"
    }

    private func animateMenu(_ action: ClipboardFeedback) {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        menuAnimation?.invalidate()
        let direction = action == .copy ? 1 : -1
        let mode = model.data.mode
        let start = ProcessInfo.processInfo.systemUptime
        let duration = 0.34
        drawMenu(mode: mode, clockwise: direction * 5)
        let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self else { timer.invalidate(); return }
                let progress = min(1, (ProcessInfo.processInfo.systemUptime - start) / duration)
                let angle = Int((18 * sin(.pi * progress)).rounded())
                self.drawMenu(mode: mode, clockwise: direction * angle)
                if progress == 1 {
                    timer.invalidate()
                    self.menuAnimation = nil
                }
            }
        }
        menuAnimation = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    // MARK: - Floating macOS Mode / Feedback HUD

    private func showHUD(_ notice: HUDNotice) {
        hudDismissWork?.cancel()
        let panel = hudPanel ?? ModeHUDPanel()
        hudPanel = panel
        let content = ModeHUDView(notice: notice, accent: model.displayPreferences.accent)
        let hosting = NSHostingController(rootView: content)
        let fitting = hosting.sizeThatFits(in: CGSize(width: 340, height: 80))
        let size = CGSize(width: max(200, min(330, fitting.width)), height: max(46, fitting.height))
        panel.contentViewController = hosting
        let screen = NSScreen.main ?? NSScreen.screens.first
        if let visible = screen?.visibleFrame {
            let x = visible.midX - size.width / 2
            let y = visible.maxY - size.height - 16
            panel.setFrame(CGRect(x: x.rounded(), y: y.rounded(), width: size.width, height: size.height), display: true)
        }
        panel.alphaValue = 1
        panel.orderFrontRegardless()

        let dismiss = DispatchWorkItem { [weak panel] in
            guard let panel else { return }
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.24
                panel.animator().alphaValue = 0
            }, completionHandler: {
                MainActor.assumeIsolated { panel.orderOut(nil) }
            })
        }
        hudDismissWork = dismiss
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.45, execute: dismiss)
    }

    // MARK: - Desktop Pet

    private func showPet(_ show: Bool) {
        guard show else {
            petPanel?.controls.dismiss()
            petPanel?.orderOut(nil)
            return
        }
        if petPanel == nil {
            let size = PetSize.panel(scale: model.petScale)
            let panel = PetPanel(contentRect: NSRect(origin: .zero, size: size),
                                 styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            panel.title = "小记"
            panel.minSize = NSSize(width: 40, height: 40)
            panel.contentMinSize = NSSize(width: 40, height: 40)
            let petHost = DragHostingView(rootView: DesktopPet(model: model, contextControls: panel.controls,
                openTrash: { [weak self] in self?.showWindow(.trash) },
                openSettings: { [weak self] in self?.showWindow(.settings, scrollToPet: true) }))
            petHost.sizingOptions = []
            petHost.frame = NSRect(origin: .zero, size: size)
            panel.contentView = petHost
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.isMovableByWindowBackground = true
            panel.isFloatingPanel = model.displayPreferences.petPlacement == .floating
            panel.level = model.displayPreferences.petPlacement.level
            panel.hidesOnDeactivate = false
            panel.becomesKeyOnlyIfNeeded = true
            panel.collectionBehavior = model.displayPreferences.petPlacement.behavior
            if let screen = NSScreen.main?.visibleFrame {
                panel.setFrameOrigin(NSPoint(x: screen.maxX - size.width - 28, y: screen.minY + 25))
            }
            if !model.preview {
                if panel.setFrameUsingName("StackPaste.DesktopPet") {
                    let origin = panel.frame.origin
                    if let screen = NSScreen.screens.first(where: { $0.visibleFrame.intersects(panel.frame) }) {
                        let boundary = screen.visibleFrame
                        let x = min(max(origin.x, boundary.minX), boundary.maxX - size.width)
                        let y = min(max(origin.y, boundary.minY), boundary.maxY - size.height)
                        panel.setFrame(NSRect(origin: NSPoint(x: x, y: y), size: size), display: false)
                    }
                }
                panel.setFrameAutosaveName("StackPaste.DesktopPet")
            }
            petPanel = panel
        }
        resizePet(model.petScale)
        petPanel?.orderFrontRegardless()
    }

    private func placePet(_ placement: PetPlacement) {
        guard let panel = petPanel else { return }
        panel.isFloatingPanel = placement == .floating
        panel.collectionBehavior = placement.behavior
        panel.level = placement.level
        if panel.isVisible { panel.orderFrontRegardless() }
    }

    private func resizePet(_ scale: Double) {
        guard let panel = petPanel else { return }
        let size = PetSize.panel(scale: scale)
        guard panel.frame.size != size else { return }
        let origin = CGPoint(x: panel.frame.midX - size.width / 2, y: panel.frame.minY)
        let bounds = panel.screen?.visibleFrame ?? NSScreen.main?.visibleFrame
        let frame = PetSize.fit(CGRect(origin: origin, size: size), in: bounds)
        panel.setFrame(frame, display: true)
        panel.contentView?.frame = NSRect(origin: .zero, size: frame.size)
        panel.contentView?.needsLayout = true
    }

    // MARK: - Status Popover & Side-Docked Quick Look

    @objc private func statusClicked() {
        pendingStatusOpen?.cancel()
        if statusPanel?.isVisible == true { closeStatusPanel() }
        else if let anchor = statusAnchor() { showPopover(at: anchor) }
        else { waitForStatusAnchor() }
    }

    private func statusContextMenu() -> NSMenu {
        pendingStatusOpen?.cancel()
        closeStatusPanel()
        let menu = NSMenu()
        let nextMode: PasteMode = model.data.mode == .stack ? .classic : .stack
        menu.addItem(command("切换至\(nextMode.title)（⌥点击）", #selector(toggleModeAction)))
        if model.data.mode == .stack {
            let nextOrder: StackOrder = model.data.stackOrder == .lifo ? .fifo : .lifo
            menu.addItem(command("出栈顺序切换为\(nextOrder.shortTitle)", #selector(toggleOrderAction)))
        }
        menu.addItem(.separator())
        menu.addItem(command("打开主页", #selector(openManager)))
        menu.addItem(command("回收站", #selector(openTrash)))
        let undo = command("撤销上次操作", #selector(undo))
        undo.isEnabled = model.canUndo
        menu.addItem(undo)
        menu.addItem(.separator())
        menu.addItem(command(model.data.desktopPet ? "隐藏桌面小羊" : "显示桌面小羊", #selector(togglePet)))
        menu.addItem(command("偏好设置…", #selector(openSettings)))
        menu.addItem(.separator())
        menu.addItem(command("退出贴贴", #selector(quit)))
        menu.autoenablesItems = false
        return menu
    }

    @objc private func toggleModeAction() { toggleModeFromGesture() }
    @objc private func toggleOrderAction() { model.toggleStackOrder() }
    @objc private func togglePet() { model.setDesktopPet(!model.data.desktopPet) }
    @objc private func openSettings() { showWindow(.settings) }

    private func statusContains(_ point: NSPoint) -> Bool {
        guard let button = statusItem?.button, let window = button.window else { return false }
        return window.convertToScreen(button.convert(button.bounds, to: nil)).insetBy(dx: -2, dy: -1).contains(point)
    }

    private struct StatusAnchor {
        let window: NSWindow
        let buttonFrame: CGRect
        let panelFrame: CGRect
    }

    private func statusAnchor() -> StatusAnchor? {
        guard statusItem?.isVisible == true, let button = statusItem?.button, !button.isHiddenOrHasHiddenAncestor,
              let window = button.window, window.isVisible, let screen = window.screen else { return nil }
        let position = window.convertToScreen(button.convert(button.bounds, to: nil))
        let area = CGRect(x: screen.frame.minX, y: screen.visibleFrame.minY,
                          width: screen.frame.width, height: screen.visibleFrame.height)
        let panel = StatusPanel.placement(anchor: position, screen: area)
        guard !panel.isEmpty else { return nil }
        return StatusAnchor(window: window, buttonFrame: position, panelFrame: panel)
    }

    private func waitForStatusAnchor(previous: CGRect? = nil, attempts: Int = 18) {
        pendingStatusOpen?.cancel()
        guard statusPanel?.isVisible != true, attempts > 0 else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let anchor = self.statusAnchor()
            if let anchor, anchor.buttonFrame == previous {
                self.showPopover(at: anchor)
            } else {
                self.waitForStatusAnchor(previous: anchor?.buttonFrame, attempts: attempts - 1)
            }
        }
        pendingStatusOpen = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (attempts == 18 ? 0.3 : 0.09), execute: work)
    }

    private func showPopover(at anchor: StatusAnchor) {
        guard statusPanel?.isVisible != true else { return }
        pendingStatusOpen = nil
        let anchorWindow = anchor.window
        let app = NSWorkspace.shared.frontmostApplication
        rememberPasteTarget(app)
        model.refreshCurrentPreview(source: app?.localizedName ?? "系统剪贴板", bundle: app?.bundleIdentifier)
        let frame = anchor.panelFrame
        let panel = statusPanel ?? StatusPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                                               backing: .buffered, defer: false)
        panel.title = "贴贴剪贴板"
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .ignoresCycle]
        if #available(macOS 14, *) { panel.animationBehavior = .none }
        panelInteraction.reset()
        panelInteraction.commandDown = NSEvent.modifierFlags.contains(.command)
        panel.contentViewController = NSHostingController(rootView: StatusPopover(
            model: model,
            open: { [weak self] section in self?.showWindow(section) },
            edit: { [weak self] clip in self?.openEditor(clip) },
            createSnippet: { [weak self] clip in self?.openSnippetDraft(from: clip) },
            requestAccess: { [weak self] in self?.openAccess() },
            quit: { [weak self] in self?.quit() },
            close: { [weak self] in self?.closeStatusPanel() },
            transfer: { [weak self] action in self?.transfer(action) },
            size: frame.size,
            interaction: panelInteraction,
            paste: { [weak self] in self?.pasteToOriginalCursor($0) }
        ))
        panel.setFrame(frame, display: false)
        statusPanel = panel
        panel.orderFrontRegardless()
        panel.makeKeyAndOrderFront(nil)

        let buttons: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: buttons) { [weak self, weak panel] _ in
            let point = NSEvent.mouseLocation
            guard let self, !self.statusContains(point),
                  panel?.frame.contains(point) != true,
                  self.quickLookPanel?.isVisible != true || self.quickLookPanel?.frame.contains(point) != true else { return }
            self.closeStatusPanel()
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: buttons) { [weak self, weak anchorWindow, weak panel] event in
            if let eventWindow = event.window,
               eventWindow !== panel,
               eventWindow !== anchorWindow,
               eventWindow !== self?.quickLookPanel,
               eventWindow.level.rawValue < NSWindow.Level.popUpMenu.rawValue,
               self?.statusContains(NSEvent.mouseLocation) != true {
                self?.closeStatusPanel()
            }
            return event
        }
    }

    private func syncPopoverQuickLook(_ clip: Clip?) {
        guard let clip, let anchorPanel = statusPanel, anchorPanel.isVisible else {
            quickLookPanel?.orderOut(nil)
            return
        }
        let screen = anchorPanel.screen ?? NSScreen.main ?? NSScreen.screens.first
        let visibleArea = screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let frame = QuickLookPanel.placement(beside: anchorPanel.frame, screen: visibleArea, for: clip)
        let panel = quickLookPanel ?? QuickLookPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                                                     backing: .buffered, defer: false)
        panel.title = "贴贴快速预览"
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .ignoresCycle]
        if #available(macOS 14, *) { panel.animationBehavior = .none }

        let view = HistoryPreview(
            model: model,
            clip: clip,
            close: { [weak self] in self?.panelInteraction.preview = nil },
            paste: { [weak self] in self?.pasteToOriginalCursor($0) }
        )
        .id(clip.id)
        .frame(width: frame.width, height: frame.height)
        .environment(\.woolAccent, model.displayPreferences.accent)

        panel.contentViewController = NSHostingController(rootView: view)
        panel.setFrame(frame, display: true)
        quickLookPanel = panel
        panel.orderFrontRegardless()
    }

    private func closeStatusPanel() {
        if let outsideMonitor { NSEvent.removeMonitor(outsideMonitor); self.outsideMonitor = nil }
        if let localMonitor { NSEvent.removeMonitor(localMonitor); self.localMonitor = nil }
        quickLookPanel?.orderOut(nil)
        statusPanel?.orderOut(nil)
        panelInteraction.reset()
    }

    // MARK: - Keyboard Navigation & Quick Look (Spacebar + ↑↓ Live Switch + ⌘1..9)

    private func handleHistoryKey(_ event: NSEvent) -> NSEvent? {
        guard let eventWindow = event.window ?? NSApp.keyWindow else { return event }
        let inPanel = (eventWindow === statusPanel && statusPanel?.isVisible == true)
            || (eventWindow === quickLookPanel && quickLookPanel?.isVisible == true)
        let interaction: HistoryInteraction
        if inPanel {
            interaction = panelInteraction
        } else if eventWindow === window && navigation.section.supportsQuickLook && eventWindow.attachedSheet == nil {
            interaction = workspaceInteraction
        } else {
            return event
        }

        let commandDown = event.modifierFlags.contains(.command)
        if interaction.commandDown != commandDown { interaction.commandDown = commandDown }
        guard event.type == .keyDown else { return event }
        let modifiers = event.modifierFlags.intersection([.command, .control, .shift, .option])

        if event.keyCode == 53 && modifiers.isEmpty {
            if interaction.preview != nil { interaction.preview = nil; return nil }
            if interaction.selectedIDs.count > 1 { interaction.resetSelection(); return nil }
            if inPanel { closeStatusPanel(); return nil }
        }
        if let id = interaction.clipID(for: event), let clip = model.record(id) {
            if !event.isARepeat { pasteToOriginalCursor(clip) }
            return nil
        }
        let editing = (eventWindow.firstResponder as? NSTextView)?.isFieldEditor == true

        // Cmd+Z: Undo deletion / stack removal / pop (when not typing in a text field)
        if event.keyCode == 6, modifiers == .command, !editing {
            if !event.isARepeat {
                _ = model.undoLastAction(announce: false)
            }
            return nil
        }

        // Cmd+A: Select all visible/filtered clips in active list
        if event.keyCode == 0, modifiers == .command, !editing, interaction.deleteScope != .none {
            if !event.isARepeat {
                interaction.selectAll(resolve: { model.record($0) })
            }
            return nil
        }

        // Backspace (51) or Forward Delete (117): move selected items to Trash (or purge in Trash)
        if [51, 117].contains(event.keyCode), modifiers.isEmpty, !editing,
           interaction.deleteScope != .none {
            let ids = interaction.orderedSelectedIDs()
            if !ids.isEmpty {
                if !event.isARepeat {
                    let nextID = interaction.nextSelectionID(afterRemoving: Set(ids))
                    switch interaction.deleteScope {
                    case .stack:
                        _ = model.softDeleteClips(ids, fromStackOnly: true)
                    case .history:
                        _ = model.softDeleteClips(ids, fromStackOnly: false)
                    case .trash:
                        _ = model.permanentlyDeleteFromTrash(ids)
                    case .none:
                        break
                    }
                    if let nextID, let nextClip = model.record(nextID) {
                        interaction.select(nextClip)
                    } else {
                        interaction.resetSelection()
                    }
                }
                return nil
            }
        }

        if event.keyCode == 49, modifiers.isEmpty, !editing, let selection = interaction.selected {
            if !event.isARepeat {
                interaction.preview = interaction.preview == nil ? model.record(selection.id) : nil
            }
            return nil
        }
        if event.keyCode == 36, modifiers.isEmpty, !editing, let selection = interaction.selected {
            if !event.isARepeat, let clip = model.record(selection.id) { pasteToOriginalCursor(clip) }
            return nil
        }
        // Arrow Up/Down navigates the FULL filtered list with auto-scroll AND live-switches Quick Look preview!
        // Shift + Up/Down extends contiguous multi-selection when not editing search text.
        if [125, 126].contains(event.keyCode), modifiers.isEmpty || (modifiers == .shift && !editing) {
            let offset = event.keyCode == 125 ? 1 : -1
            if interaction.navigate(by: offset, extendSelection: modifiers == .shift, resolve: { model.record($0) }) {
                if eventWindow !== quickLookPanel { eventWindow.makeFirstResponder(nil) }
                return nil
            }
        }
        return event
    }

    func windowDidResignKey(_ notification: Notification) {
        workspaceInteraction.commandDown = false
    }

    private func rememberPasteTarget(_ app: NSRunningApplication?) {
        guard let app, app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        lastPasteTarget = app
    }

    private func pasteToOriginalCursor(_ clip: Clip) {
        guard let target = lastPasteTarget, !target.isTerminated else {
            model.notify("请先在目标应用中放置输入光标。")
            return
        }
        guard AXIsProcessTrusted(), CGPreflightPostEventAccess() else {
            model.notify("即时粘贴需要辅助功能权限，可在菜单中检查权限。")
            return
        }
        guard !model.keyboardStatus.secureInput else {
            model.notify("安全输入期间无法发送即时粘贴。")
            return
        }
        let request = UUID()
        pasteRequest = request
        closeStatusPanel()
        workspaceInteraction.preview = nil
        if NSWorkspace.shared.frontmostApplication?.processIdentifier != target.processIdentifier {
            target.activate(options: .activateIgnoringOtherApps)
        }
        DispatchQueue.main.async { [weak self] in
            self?.finishDirectPaste(clip, to: target, request: request, attempts: 20)
        }
    }

    private func finishDirectPaste(_ clip: Clip, to target: NSRunningApplication, request: UUID, attempts: Int) {
        guard pasteRequest == request else { return }
        guard attempts > 0, !target.isTerminated else {
            model.notify("无法切回原应用，请重新选择粘贴目标。")
            return
        }
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == target.processIdentifier else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { [weak self] in
                self?.finishDirectPaste(clip, to: target, request: request, attempts: attempts - 1)
            }
            return
        }
        if model.stageDirectPaste(clip), keyboard.postDirectPaste(to: target.processIdentifier) {
            model.didSendDirectPaste()
        }
    }

    // MARK: - Main Workspace Window (Native Full-Size Content + Transparent Titlebar)

    private func openEditor(_ clip: Clip?) {
        showWindow(.stack)
        navigation.draft = model.draft(for: clip)
    }

    private func openSnippetDraft(from clip: Clip) {
        showWindow(.snippets)
        navigation.snippetDraft = model.snippetDraft(from: clip)
    }

    private func showWindow(_ section: WorkspaceSection, scrollToPet: Bool = false) {
        rememberPasteTarget(NSWorkspace.shared.frontmostApplication)
        closeStatusPanel()
        navigation.desktopSettingsRequest = scrollToPet ? UUID() : nil
        navigation.section = section
        if window == nil {
            let initialSize = NSSize(width: 920, height: 620)
            let newWindow = NSWindow(
                contentRect: NSRect(origin: .zero, size: initialSize),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            newWindow.title = "贴贴 · WoolClip"
            newWindow.titlebarAppearsTransparent = true
            newWindow.titleVisibility = .hidden
            newWindow.isOpaque = true
            newWindow.backgroundColor = .windowBackgroundColor
            newWindow.contentMinSize = NSSize(width: 740, height: 520)
            let host = NSHostingController(rootView: WorkspaceView(
                model: model,
                requestAccess: { [weak self] in self?.openAccess() },
                transfer: { [weak self] action in self?.transfer(action) },
                navigation: navigation,
                historyInteraction: workspaceInteraction,
                paste: { [weak self] in self?.pasteToOriginalCursor($0) }
            ))
            if #available(macOS 13.3, *) {
                host.safeAreaRegions = []
            }
            newWindow.contentViewController = host
            newWindow.setContentSize(initialSize)
            newWindow.isReleasedWhenClosed = false
            newWindow.delegate = self
            newWindow.center()
            if !model.preview { newWindow.setFrameAutosaveName("StackPaste.Workspace") }
            window = newWindow
        }
        if #available(macOS 14, *) { NSApp.activate() }
        else { NSApp.activate(ignoringOtherApps: true) }
        window?.makeKeyAndOrderFront(nil)
    }

    private func transfer(_ action: ArchiveAction) {
        closeStatusPanel()
        if #available(macOS 14, *) { NSApp.activate() }
        else { NSApp.activate(ignoringOtherApps: true) }
        switch action {
        case .importFile:
            let picker = NSOpenPanel()
            picker.allowedContentTypes = [.json]
            picker.allowsMultipleSelection = false
            picker.message = "选择贴贴备份或 PasteNow 导出的 JSON。"
            picker.prompt = "导入"
            picker.begin { [weak self] response in
                guard response == .OK, let url = picker.url, let self else { return }
                do {
                    let archive = try ClipboardArchive.decode(Data(contentsOf: url, options: .mappedIfSafe))
                    let result = try self.model.importArchive(archive)
                    self.showWindow(.history)
                    self.model.notify("已导入 \(result.added) 条剪贴记录" + (result.skipped == 0 ? "" : "，跳过 \(result.skipped) 条"))
                } catch { self.showTransferError("导入失败", error: error) }
            }
        case .exportFile:
            let saver = NSSavePanel()
            saver.allowedContentTypes = [.json]
            saver.nameFieldStringValue = "StackPaste-Backup-\(Date().formatted(.iso8601.year().month().day())).json"
            saver.message = "备份是明文 JSON，含剪贴记录和常用组件。请选择安全的存放位置。"
            saver.prompt = "导出"
            saver.begin { [weak self] response in
                guard response == .OK, let url = saver.url, let self else { return }
                do {
                    let bytes = try self.model.exportArchive()
                    try bytes.write(to: url, options: .atomic)
                    self.model.notify("备份已导出")
                } catch { self.showTransferError("导出失败", error: error) }
            }
        }
    }

    private func showTransferError(_ title: String, error: Error) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = error.localizedDescription
        alert.addButton(withTitle: "关闭")
        alert.runModal()
    }

    @objc private func openManager() { showWindow(.stack) }
    @objc private func openTrash() { showWindow(.trash) }
    @objc private func undo() { _ = model.undoLastAction(announce: true) }
    @objc private func openAccess() {
        closeStatusPanel()
        keyboard.refresh()
        let report = model.keyboardStatus
        let alert = NSAlert()
        alert.messageText = "贴贴的快捷键诊断"
        let yes = { (passed: Bool) in passed ? "通过" : "未通过" }
        alert.informativeText = """
        输入监控：\(yes(report.listening))　辅助功能：\(yes(report.accessibility))
        全局键盘监听：\(yes(report.tap))　已收到过 ⌘V：\(yes(report.sawPaste))
        安全输入：\(report.secureInput ? "正在使用，可能拦截按键" : "未开启")
        剪贴板读取：\(model.clipboardDenied ? "已拒绝" : "未被系统拒绝")

        本次运行的 App
        \(Bundle.main.bundleURL.path)

        如果设置中已打开，但这里仍是未通过，请对照路径移除旧的贴贴条目，重新添加当前这份 App，然后退出再打开。
        """
        alert.addButton(withTitle: "输入监控")
        alert.addButton(withTitle: "辅助功能")
        if model.clipboardDenied { alert.addButton(withTitle: "剪贴板设置") }
        alert.addButton(withTitle: "关闭")
        if #available(macOS 14, *) { NSApp.activate() }
        else { NSApp.activate(ignoringOtherApps: true) }
        let result = alert.runModal()
        if result == .alertFirstButtonReturn { keyboard.requestInputMonitoring() }
        if result == .alertSecondButtonReturn { keyboard.requestAccessibility() }
        if model.clipboardDenied && result == .alertThirdButtonReturn { keyboard.openPrivacy("Privacy_Pasteboard") }
    }
    @objc private func quit() { NSApp.terminate(nil) }

    private func command(_ title: String, _ selector: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: selector, keyEquivalent: key)
        item.target = self
        return item
    }

    private func installMenus() {
        let bar = NSMenu()
        let app = NSMenuItem()
        app.submenu = NSMenu(title: "贴贴")
        app.submenu?.addItem(command("打开主窗口", #selector(openManager)))
        app.submenu?.addItem(command("偏好设置…", #selector(openSettings), key: ","))
        app.submenu?.addItem(.separator())
        app.submenu?.addItem(command("退出贴贴", #selector(quit), key: "q"))
        bar.addItem(app)

        let edit = NSMenuItem()
        let menu = NSMenu(title: "编辑")
        edit.submenu = menu
        menu.addItem(withTitle: "撤销", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = menu.addItem(withTitle: "重做", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(.separator())
        menu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        menu.addItem(withTitle: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        menu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        menu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        bar.addItem(edit)
        NSApp.mainMenu = bar
    }
}

// MARK: - Supporting Panels & Controls

private final class DragHostingView<Content: View>: NSHostingView<Content> {
    override var mouseDownCanMoveWindow: Bool { true }
}

final class StatusPanel: NSPanel {
    override var canBecomeKey: Bool { true }

    static func placement(anchor: CGRect, screen: CGRect) -> CGRect {
        guard !anchor.isEmpty, anchor.midX >= screen.minX, anchor.midX <= screen.maxX,
              abs(anchor.minY - screen.maxY) <= 48 else { return .zero }
        let width = max(0, min(378, screen.width - 12))
        let left = max(screen.minX + 6, min(anchor.midX - width / 2, screen.maxX - width - 6))
        let top = min(anchor.minY, screen.maxY) - 4
        let height = min(608, max(0, top - screen.minY - 8))
        return CGRect(x: left, y: top - height, width: width, height: height)
    }
}

private final class ModeHUDPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }
}

private struct ModeHUDView: View {
    let notice: HUDNotice
    let accent: AccentTheme

    var body: some View {
        HStack(spacing: 10) {
            if let mode = notice.mode {
                Image(nsImage: MenuArtwork.emblem(mode))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 24, height: 21)
            } else {
                Image(systemName: notice.icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(accent.primary)
            }
            VStack(alignment: .leading, spacing: 1.5) {
                Text(notice.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                if let subtitle = notice.subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(Color.quiet)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 10)
        .background(FrostedSurface(material: .hudWindow))
        .clipShape(Capsule())
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75))
    }
}

private final class PetPanel: NSPanel {
    let controls = PetControls()
    override var canBecomeKey: Bool { true }
}

final class StatusItemInput: NSView {
    var primaryClick: (() -> Void)?
    var optionClick: (() -> Void)?
    var contextMenu: (() -> NSMenu?)?
    private var primaryDown = false
    private var optionDown = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) {
            if let menu = menu(for: event) { NSMenu.popUpContextMenu(menu, with: event, for: self) }
            return
        }
        primaryDown = true
        optionDown = event.modifierFlags.contains(.option)
        (superview as? NSStatusBarButton)?.highlight(true)
    }

    override func mouseUp(with event: NSEvent) {
        guard primaryDown else { return }
        let useOption = optionDown || event.modifierFlags.contains(.option)
        primaryDown = false
        optionDown = false
        (superview as? NSStatusBarButton)?.highlight(false)
        if bounds.contains(convert(event.locationInWindow, from: nil)) {
            if useOption { optionClick?() }
            else { primaryClick?() }
        }
    }

    override func menu(for event: NSEvent) -> NSMenu? { contextMenu?() }
}
