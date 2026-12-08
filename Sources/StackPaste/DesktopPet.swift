import AppKit
import Combine
import SwiftUI
import WebKit

enum PetSize {
    static let range = 0.25...2.50
    static let controlsSize = CGSize(width: 144, height: 28)
    static let controlsBottom: CGFloat = 2
    static func clamp(_ scale: Double) -> Double {
        guard scale.isFinite else { return 1 }
        let clamped = min(range.upperBound, max(range.lowerBound, scale))
        return (clamped * 100).rounded() / 100
    }
    static func artwork(scale: Double) -> CGSize {
        CGSize(width: (182 * clamp(scale)).rounded(), height: (141 * clamp(scale)).rounded())
    }
    static func panel(scale: Double) -> CGSize {
        let art = artwork(scale: scale)
        return CGSize(width: max(148, art.width + 8), height: art.height + 4 + controlsSize.height + controlsBottom)
    }
    static func controlsBounds(in size: CGSize) -> CGRect {
        CGRect(x: (size.width - controlsSize.width) / 2, y: controlsBottom,
               width: controlsSize.width, height: controlsSize.height)
    }
    static func fit(_ frame: CGRect, in bounds: CGRect?) -> CGRect {
        guard let bounds else { return frame }
        let x = min(max(frame.minX, bounds.minX), max(bounds.minX, bounds.maxX - frame.width))
        let y = min(max(frame.minY, bounds.minY), max(bounds.minY, bounds.maxY - frame.height))
        return CGRect(origin: CGPoint(x: x, y: y), size: frame.size)
    }
}

@MainActor
final class PetControls: ObservableObject {
    @Published private(set) var visible = false
    private var globalMonitor: Any?
    private var localMonitor: Any?

    func toggle(from artwork: NSView) {
        if visible { dismiss(); return }
        guard let window = artwork.window else { return }
        visible = true
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in self?.dismiss() }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [clicks, .keyDown]) { [weak self, weak window, weak artwork] event in
            if event.type == .keyDown {
                if event.keyCode == 53 { self?.dismiss() }
                return event
            }
            if let window, event.window === window {
                let point = event.locationInWindow
                if PetSize.controlsBounds(in: window.frame.size).contains(point) { return event }
                if let artwork, event.type == .rightMouseDown || event.modifierFlags.contains(.control),
                   artwork.bounds.contains(artwork.convert(point, from: nil)) {
                    return event // The artwork handles the second context click.
                }
            }
            self?.dismiss()
            return event
        }
    }

    func dismiss() {
        guard visible else { return }
        visible = false
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor); self.globalMonitor = nil }
        if let localMonitor { NSEvent.removeMonitor(localMonitor); self.localMonitor = nil }
    }
}

struct DesktopPet: View {
    @ObservedObject var model: ClipboardModel
    @ObservedObject var contextControls: PetControls
    var openTrash: () -> Void
    var openSettings: () -> Void
    @ViewState private var loadFailed = false

    var body: some View {
        let artwork = PetSize.artwork(scale: model.petScale)
        let panel = PetSize.panel(scale: model.petScale)
        return VStack(spacing: 4) {
            RiveSheep(model: model, failed: $loadFailed, contextClick: contextControls.toggle)
                .frame(width: artwork.width, height: artwork.height)
                .accessibilityLabel(L("pet.a11y.label"))
            Group {
                if contextControls.visible {
                    controls
                } else if loadFailed {
                    Text(L("pet.loadFailed")).font(.system(size: 10)).foregroundStyle(Color.quiet)
                } else if model.trashIsFull {
                    Button(L("pet.trashFull"), action: openTrash)
                        .font(.system(size: 10, weight: .semibold)).buttonStyle(.plain)
                        .padding(.horizontal, 6).padding(.vertical, 2).background(.regularMaterial, in: Capsule())
                }
            }.frame(height: PetSize.controlsSize.height)
        }
        .frame(width: panel.width, height: panel.height, alignment: .top)
        .id(model.displayPreferences.language)
    }

    private var controls: some View {
        HStack(spacing: 0) {
            control(L("pet.btn.settings"), icon: "gearshape") {
                contextControls.dismiss()
                openSettings()
            }
            Rectangle().fill(Color.line).frame(width: 1, height: 12)
            control(L("pet.btn.hide"), icon: "eye.slash") {
                contextControls.dismiss()
                model.setDesktopPet(false)
            }
        }
        .frame(width: PetSize.controlsSize.width, height: PetSize.controlsSize.height)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.line).allowsHitTesting(false))
    }

    private func control(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(size: 11, weight: .medium)).foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }.buttonStyle(ClipCopyButtonStyle())
    }
}

private final class PetSurface: NSView {
    let web: WKWebView
    var onClick: (() -> Void)?
    var onDoubleClick: (() -> Void)?
    var onContext: (() -> Void)?
    var onMove: (() -> Void)?
    var onResize: (() -> Void)?
    private var pointerStart: CGPoint?
    private var windowStart: CGPoint?
    private var isDragging = false
    private var pressedCount = 1
    private var pendingClick: DispatchWorkItem?

    init(configuration: WKWebViewConfiguration) {
        web = WKWebView(frame: .zero, configuration: configuration)
        super.init(frame: .zero)
        web.frame = bounds
        web.autoresizingMask = [.width, .height]
        addSubview(web)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(L("pet.a11y.label"))
        setAccessibilityHelp(L("pet.a11y.help"))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        web.frame = bounds
        onResize?()
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        // Keep the renderer's internal content views out of AppKit's mouse event dispatch.
        super.hitTest(point) == nil ? nil : self
    }

    override var mouseDownCanMoveWindow: Bool { false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { rightMouseDown(with: event); return }
        guard let window else { return }
        pressedCount = event.clickCount
        if pressedCount == 2 { pendingClick?.cancel(); pendingClick = nil }
        pointerStart = window.convertPoint(toScreen: event.locationInWindow)
        windowStart = window.frame.origin
        isDragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window, let pointerStart, let windowStart else { return }
        let now = window.convertPoint(toScreen: event.locationInWindow)
        let dx = now.x - pointerStart.x
        let dy = now.y - pointerStart.y
        if isDragging || hypot(dx, dy) >= 4 {
            isDragging = true
            window.setFrameOrigin(CGPoint(x: windowStart.x + dx, y: windowStart.y + dy))
        }
    }

    override func mouseUp(with event: NSEvent) {
        guard pointerStart != nil else { return }
        defer { pointerStart = nil; windowStart = nil; isDragging = false }
        if isDragging { onMove?() }
        else if pressedCount == 2 { onDoubleClick?() }
        else if pressedCount == 1 {
            pendingClick?.cancel()
            let action = DispatchWorkItem { [weak self] in
                self?.pendingClick = nil
                self?.onClick?()
            }
            pendingClick = action
            DispatchQueue.main.asyncAfter(deadline: .now() + NSEvent.doubleClickInterval, execute: action)
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        pendingClick?.cancel()
        pendingClick = nil
        onContext?()
    }

    override func accessibilityPerformPress() -> Bool { onClick?(); return onClick != nil }
}

private struct RiveSheep: NSViewRepresentable {
    let model: ClipboardModel
    @Binding var failed: Bool
    let contextClick: (NSView) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(failed: $failed) }

    func makeNSView(context: Context) -> PetSurface {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        // WebKit paints a page backdrop even when the HTML and overscroll colors are clear.
        if config.responds(to: NSSelectorFromString("_setDrawsBackground:")) {
            config.setValue(false, forKey: "drawsBackground")
        }
        config.userContentController.add(context.coordinator, name: "pet")
        let surface = PetSurface(configuration: config)
        let web = surface.web
        surface.onMove = { [weak surface, weak model] in
            if model?.preview == false { surface?.window?.saveFrame(usingName: "StackPaste.DesktopPet") }
        }
        web.underPageBackgroundColor = .clear
        web.navigationDelegate = context.coordinator
        context.coordinator.web = web
        context.coordinator.connect(model)
        if let file = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Rive") {
            web.loadFileURL(file, allowingReadAccessTo: file.deletingLastPathComponent())
        } else {
            DispatchQueue.main.async { failed = true }
        }
        return surface
    }

    func updateNSView(_ surface: PetSurface, context: Context) {
        let coordinator = context.coordinator
        surface.onClick = { [weak coordinator] in
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { coordinator?.enqueue("Wake", 1) }
        }
        surface.onDoubleClick = { [weak model] in
            guard let model else { return }
            model.setMode(model.data.mode == .stack ? .classic : .stack, announce: true)
        }
        surface.onContext = { [weak surface] in if let surface { contextClick(surface) } }
        surface.onResize = { [weak coordinator] in coordinator?.resize() }
        coordinator.resize()
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        weak var web: WKWebView?
        var failed: Binding<Bool>
        private var subscriptions: Set<AnyCancellable> = []
        private var upright = false
        private var ready = false
        private var motion = PetMotionPreferences()
        private var pending: [(String, Int)] = []

        init(failed: Binding<Bool>) { self.failed = failed }

        func connect(_ model: ClipboardModel) {
            model.$data.map(\.mode).removeDuplicates().sink { [weak self] mode in
                guard let self else { return }
                self.upright = mode == .stack
                if self.ready { self.web?.evaluateJavaScript("window.setSheepMode(\(self.upright))") }
            }.store(in: &subscriptions)
            model.$displayPreferences.map(\.petMotion).removeDuplicates().sink { [weak self] motion in
                guard let self else { return }
                self.motion = motion
                self.applyMotion()
            }.store(in: &subscriptions)
            model.petActions.sink { [weak self, weak model] action in
                guard model?.data.desktopPet == true, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
                switch action {
                case let .write(count): self?.enqueue("Write", count)
                case .discard: self?.enqueue("Discard", 1)
                case .recover: self?.enqueue("Recover", 1)
                }
            }.store(in: &subscriptions)
        }

        private func applyMotion() {
            guard ready, let encoded = try? JSONEncoder().encode(PetActivity.allCases.filter(motion.activities.contains)),
                  let list = String(data: encoded, encoding: .utf8) else { return }
            web?.evaluateJavaScript("window.setSheepSchedule(\(list), \(motion.interval))")
        }

        func enqueue(_ name: String, _ count: Int) {
            if ready { web?.evaluateJavaScript("window.queueSheepAction('\(name)', \(count))") }
            else { pending.append((name, count)) }
        }

        func resize() {
            guard ready else { return }
            web?.evaluateJavaScript("window.resizeSheep && window.resizeSheep()")
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            do {
                guard let directory = webView.url?.deletingLastPathComponent() else { failed.wrappedValue = true; return }
                let wasm = try Data(contentsOf: directory.appendingPathComponent("rive.wasm")).base64EncodedString()
                let art = try Data(contentsOf: directory.appendingPathComponent("Sheep.riv")).base64EncodedString()
                let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
                webView.evaluateJavaScript("window.loadSheep('\(wasm)', '\(art)', \(reduced), \(upright))") { [weak self] _, error in
                    if error != nil { self?.failed.wrappedValue = true }
                }
            } catch { failed.wrappedValue = true }
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            switch message.body as? String {
            case "ready":
                ready = true
                web?.evaluateJavaScript("window.setSheepMode(\(upright))")
                applyMotion()
                let actions = pending
                pending.removeAll()
                for (name, count) in actions { enqueue(name, count) }
            case let result? where result.hasPrefix("failed"): failed.wrappedValue = true
            default: break
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            failed.wrappedValue = true
        }
    }
}
