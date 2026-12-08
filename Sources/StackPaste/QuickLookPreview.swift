import AppKit
import Quartz
import SwiftUI
import WebKit

// MARK: - Floating Side-Docked Quick Look Panel (for Menu Bar Popover)

final class QuickLookPanel: NSPanel {
    override var canBecomeKey: Bool { true }

    static func preferredSize(for clip: Clip) -> CGSize {
        switch clip.displayKind {
        case .link: return CGSize(width: 560, height: 590)
        case .image: return CGSize(width: 500, height: 480)
        case .file: return CGSize(width: 540, height: 540)
        default: return CGSize(width: 440, height: 420)
        }
    }

    static func placement(beside anchor: CGRect, screen: CGRect, for clip: Clip) -> CGRect {
        let gap: CGFloat = 10
        let margin: CGFloat = 10
        let preferred = preferredSize(for: clip)
        let maxW = max(300, screen.width - margin * 2)
        let maxH = max(280, screen.height - margin * 2)
        let height = min(preferred.height, maxH)

        let leftSpace = anchor.minX - screen.minX - gap - margin
        let rightSpace = screen.maxX - anchor.maxX - gap - margin
        let width: CGFloat
        let x: CGFloat

        if leftSpace >= 360 || leftSpace >= rightSpace {
            width = min(preferred.width, max(320, min(leftSpace, maxW)))
            x = max(screen.minX + margin, anchor.minX - gap - width)
        } else {
            width = min(preferred.width, max(320, min(rightSpace, maxW)))
            x = min(screen.maxX - margin - width, anchor.maxX + gap)
        }
        let top = min(anchor.maxY, screen.maxY - margin)
        let y = max(screen.minY + margin, top - height)
        return CGRect(x: x.rounded(), y: y.rounded(), width: width.rounded(), height: height.rounded())
    }
}

// MARK: - Live WebView Controller (Privacy-First, Muted Autoplay)

@MainActor
final class WebPreviewController: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    @Published var pageTitle: String?
    @Published var currentURL: URL
    @Published var progress: Double = 0
    @Published var isLoading = true
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var errorMessage: String?

    let webView: WKWebView
    private var observations: [NSKeyValueObservation] = []
    private var onTitleDiscovered: ((String) -> Void)?

    init(url: URL, onTitleDiscovered: ((String) -> Void)? = nil) {
        self.currentURL = url
        self.onTitleDiscovered = onTitleDiscovered
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.mediaTypesRequiringUserActionForPlayback = .all
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        let view = WKWebView(frame: .zero, configuration: config)
        view.allowsBackForwardNavigationGestures = true
        view.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.6 Safari/605.1.15"
        self.webView = view
        super.init()
        view.navigationDelegate = self
        view.uiDelegate = self
        bindObservers()
        load(url)
    }

    deinit {
        observations.forEach { $0.invalidate() }
    }

    private func bindObservers() {
        observations = [
            webView.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
                Task { @MainActor [weak self] in self?.progress = view.estimatedProgress }
            },
            webView.observe(\.isLoading, options: [.new]) { [weak self] view, _ in
                Task { @MainActor [weak self] in self?.isLoading = view.isLoading }
            },
            webView.observe(\.title, options: [.new]) { [weak self] view, _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    let cleaned = view.title?.trimmed
                    if let cleaned, !cleaned.isEmpty {
                        self.pageTitle = cleaned
                        self.onTitleDiscovered?(cleaned)
                    }
                }
            },
            webView.observe(\.url, options: [.new]) { [weak self] view, _ in
                Task { @MainActor [weak self] in
                    if let url = view.url { self?.currentURL = url }
                }
            },
            webView.observe(\.canGoBack, options: [.new]) { [weak self] view, _ in
                Task { @MainActor [weak self] in self?.canGoBack = view.canGoBack }
            },
            webView.observe(\.canGoForward, options: [.new]) { [weak self] view, _ in
                Task { @MainActor [weak self] in self?.canGoForward = view.canGoForward }
            }
        ]
    }

    func load(_ url: URL) {
        errorMessage = nil
        currentURL = url
        var request = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 20)
        let acceptLang: String
        switch AppLocalization.shared.currentCode {
        case "zh-Hant": acceptLang = "zh-TW,zh-Hant;q=0.9,en;q=0.8"
        case "en": acceptLang = "en-US,en;q=0.9"
        case "ja": acceptLang = "ja-JP,ja;q=0.9,en;q=0.8"
        case "ko": acceptLang = "ko-KR,ko;q=0.9,en;q=0.8"
        default: acceptLang = "zh-CN,zh;q=0.9,en;q=0.8"
        }
        request.setValue(acceptLang, forHTTPHeaderField: "Accept-Language")
        webView.load(request)
    }

    func reload() {
        errorMessage = nil
        if webView.url != nil { webView.reload() }
        else { load(currentURL) }
    }

    func stop() { webView.stopLoading() }
    func goBack() { webView.goBack() }
    func goForward() { webView.goForward() }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let scheme = navigationAction.request.url?.scheme?.lowercased(),
           ["http", "https", "about", "data"].contains(scheme) {
            decisionHandler(.allow)
        } else {
            decisionHandler(.cancel)
        }
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url,
           let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
            webView.load(navigationAction.request)
        }
        return nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handleError(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        handleError(error)
    }

    private func handleError(_ error: Error) {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return }
        if nsError.domain == "WebKitErrorDomain" && nsError.code == 102 { return }
        errorMessage = error.localizedDescription
    }
}

private struct WebPreviewRepresentable: NSViewRepresentable {
    let webView: WKWebView
    func makeNSView(context: Context) -> WKWebView { webView }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}

private struct NativeFileQuickLookView: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> QLPreviewView {
        let view = QLPreviewView(frame: .zero, style: .normal) ?? QLPreviewView()
        view.autostarts = true
        view.shouldCloseWithWindow = false
        view.previewItem = url as NSURL
        return view
    }

    func updateNSView(_ nsView: QLPreviewView, context: Context) {
        if (nsView.previewItem as? URL) != url {
            nsView.previewItem = url as NSURL
            nsView.refreshPreviewItem()
        }
    }

    static func dismantleNSView(_ nsView: QLPreviewView, coordinator: ()) {
        nsView.close()
    }
}

private struct LinkQuickLookBody: View {
    let url: URL
    let rawText: String
    let clip: Clip
    let model: ClipboardModel
    let close: () -> Void
    @StateObject private var controller: WebPreviewController
    @ViewState private var viewMode: WebViewMode = .webpage
    @Environment(\.woolAccent) private var accent

    private enum WebViewMode: String, CaseIterable, Identifiable {
        case webpage, source
        var id: Self { self }
        var title: String { self == .webpage ? L("ql.tab.webpage") : L("ql.tab.source") }
    }

    init(url: URL, rawText: String, clip: Clip, model: ClipboardModel, close: @escaping () -> Void) {
        self.url = url
        self.rawText = rawText
        self.clip = clip
        self.model = model
        self.close = close
        _controller = StateObject(wrappedValue: WebPreviewController(url: url) { title in
            model.cachePageTitle(title, for: clip.id)
        })
    }

    var body: some View {
        VStack(spacing: 0) {
            // Safari-style compact navigation header
            HStack(spacing: 6) {
                HStack(spacing: 2) {
                    navButton("chevron.left", title: L("ql.nav.back"), disabled: !controller.canGoBack || viewMode == .source) {
                        controller.goBack()
                    }
                    navButton("chevron.right", title: L("ql.nav.forward"), disabled: !controller.canGoForward || viewMode == .source) {
                        controller.goForward()
                    }
                    navButton(controller.isLoading ? "xmark" : "arrow.clockwise",
                              title: controller.isLoading ? L("ql.nav.stop") : L("ql.nav.reload"),
                              disabled: viewMode == .source) {
                        if controller.isLoading { controller.stop() } else { controller.reload() }
                    }
                }

                // Centered Safari-inspired address pill
                HStack(spacing: 5) {
                    Image(systemName: controller.currentURL.scheme == "https" ? "lock.fill" : "globe")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(controller.currentURL.scheme == "https" ? Color.quiet : Color.orange)
                    Text(controller.pageTitle ?? controller.currentURL.host ?? controller.currentURL.absoluteString)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Color.ink)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if let host = controller.currentURL.host, controller.pageTitle != nil {
                        Text("· \(host)")
                            .font(.system(size: 10.5))
                            .foregroundStyle(Color.quiet)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 9)
                .frame(height: 24)
                .frame(maxWidth: .infinity)
                .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .help(controller.currentURL.absoluteString)

                // Switch Webpage <-> Raw URL
                HStack(spacing: 1) {
                    ForEach(WebViewMode.allCases) { mode in
                        let active = viewMode == mode
                        Button { viewMode = mode } label: {
                            Text(mode.title)
                                .font(.system(size: 10.5, weight: active ? .semibold : .regular))
                                .foregroundStyle(active ? Color.ink : Color.quiet)
                                .padding(.horizontal, 7)
                                .frame(height: 20)
                                .background(active ? Color(nsColor: .controlBackgroundColor) : .clear,
                                            in: RoundedRectangle(cornerRadius: 4.5, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                navButton("safari", title: L("ql.nav.openBrowser"), disabled: false) {
                    model.openAddress(controller.currentURL)
                }

                Button(action: close) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(Color.quiet)
                }
                .buttonStyle(.plain)
                .help(L("ql.close.help"))
                .accessibilityLabel(L("ql.close.a11y"))
            }
            .padding(.horizontal, 12)
            .frame(height: 42)

            // Thin Safari progress bar
            ZStack(alignment: .leading) {
                Divider().opacity(0.6)
                if viewMode == .webpage && controller.isLoading && controller.progress > 0 && controller.progress < 1 {
                    GeometryReader { geo in
                        Rectangle()
                            .fill(accent.primary)
                            .frame(width: max(18, geo.size.width * controller.progress), height: 2)
                            .animation(.easeOut(duration: 0.16), value: controller.progress)
                    }
                    .frame(height: 2)
                }
            }
            .frame(height: 2)

            // Main Body
            Group {
                if viewMode == .source {
                    rawLinkInspector
                } else if let error = controller.errorMessage {
                    webErrorView(error)
                } else {
                    ZStack {
                        WebPreviewRepresentable(webView: controller.webView)
                        if controller.isLoading && controller.progress < 0.15 {
                            VStack(spacing: 8) {
                                ProgressView().controlSize(.small)
                                Text(L("ql.loadingWeb"))
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(Color.quiet)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var rawLinkInspector: some View {
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("ql.fullUrl")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.quiet)
                    Text(rawText)
                        .font(.system(size: 12.5, design: .monospaced))
                        .textSelection(.enabled)
                        .lineSpacing(4)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                if let host = components?.host {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L("ql.urlBreakdown")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.quiet)
                        VStack(alignment: .leading, spacing: 7) {
                            infoRow(L("ql.domain"), value: host)
                            if let path = components?.path, !path.isEmpty, path != "/" {
                                infoRow(L("ql.path"), value: path)
                            }
                            if let items = components?.queryItems, !items.isEmpty {
                                Divider().opacity(0.5)
                                ForEach(Array(items.prefix(12).enumerated()), id: \.offset) { _, item in
                                    infoRow(item.name, value: item.value ?? "")
                                }
                            }
                        }
                        .padding(12)
                        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
            }
            .padding(16)
        }
    }

    private func infoRow(_ label: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(label)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(Color.quiet)
                .frame(width: 84, alignment: .leading)
            Text(value)
                .font(.system(size: 11.5, design: .monospaced))
                .textSelection(.enabled)
                .foregroundStyle(Color.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func webErrorView(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 28))
                .foregroundStyle(Color.quiet)
            Text(L("ql.webUnavailable"))
                .font(.system(size: 14, weight: .semibold))
            Text(message)
                .font(.system(size: 11.5))
                .foregroundStyle(Color.quiet)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
            Text(url.absoluteString)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Color.quiet)
                .lineLimit(2)
                .truncationMode(.middle)
                .textSelection(.enabled)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .frame(maxWidth: 360)
            HStack(spacing: 10) {
                Button(L("common.retry")) { controller.reload() }
                    .controlSize(.small)
                Button(L("ql.openInBrowser")) { model.openAddress(url) }
                    .buttonStyle(.borderedProminent)
                    .tint(accent.buttonFill)
                    .controlSize(.small)
            }
            .padding(.top, 2)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func navButton(_ symbol: String, title: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(disabled ? Color.subtle : Color.ink)
                .frame(width: 22, height: 22)
        }
        .buttonStyle(ClipboardActionStyle(cornerRadius: 5))
        .disabled(disabled)
        .help(title)
        .accessibilityLabel(title)
    }
}

// MARK: - Unified Quick Look Preview Card

struct HistoryPreview: View {
    @ObservedObject var model: ClipboardModel
    let clip: Clip
    let close: () -> Void
    var paste: ((Clip) -> Void)?
    @ViewState private var detail: ClipDetail?
    @ViewState private var revealSensitive = false
    @ViewState private var selectedFileIndex = 0
    @Environment(\.woolAccent) private var accent

    var body: some View {
        VStack(spacing: 0) {
            if case let .web(url, rawText) = detail {
                LinkQuickLookBody(url: url, rawText: rawText, clip: clip, model: model, close: close)
            } else {
                standardHeader
                Divider().opacity(0.6)
                standardBody.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Divider().opacity(0.6)
            footerBar
        }
        .background(FrostedSurface(material: .popover))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75)
                .allowsHitTesting(false)
        )
        .shadow(color: .black.opacity(0.22), radius: 22, y: 10)
        .onAppear {
            revealSensitive = false
            selectedFileIndex = 0
            detail = nil
            model.loadPreview(clip) { detail = $0 }
        }
    }

    private var standardHeader: some View {
        HStack(spacing: 10) {
            ClipSourceBadge(icon: model.appIcon(for: clip), clip: clip, size: 28)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(clip.displayKind.title)
                        .font(.system(size: 13, weight: .semibold))
                    if let mode = clip.copiedInMode {
                        Text(mode.title)
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(Color.quiet)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Color.primary.opacity(0.06), in: Capsule())
                    }
                }
                Text("\(clip.source) · \(clip.sourceDevice ?? L("device.unknown")) · \(clip.date.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 10.5))
                    .foregroundStyle(Color.quiet)
                    .lineLimit(1)
            }
            Spacer()
            Button(action: close) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(Color.quiet)
            }
            .buttonStyle(.plain)
            .help(L("ql.close.help"))
            .accessibilityLabel(L("ql.close.a11y"))
        }
        .padding(.horizontal, 14)
        .frame(height: 46)
    }

    @ViewBuilder
    private var standardBody: some View {
        switch detail {
        case .none:
            VStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(L("ql.preparing")).font(.system(size: 11.5)).foregroundStyle(Color.quiet)
            }
        case let .text(text, isCode, colorSwatch):
            if let nsColor = colorSwatch {
                colorPreview(nsColor, raw: text)
            } else {
                ScrollView {
                    Text(text)
                        .font(isCode ? .system(size: 12.5, design: .monospaced) : .system(size: 13.5))
                        .textSelection(.enabled)
                        .lineSpacing(isCode ? 3.5 : 5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background(isCode ? Color.primary.opacity(0.035) : .clear,
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .padding(isCode ? 12 : 0)
                }
            }
        case let .image(image, _):
            ZStack {
                Color.primary.opacity(0.03)
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(14)
            }
        case .files(let urls):
            filesQuickLookBody(urls)
        case let .sensitive(masked, raw, kind):
            VStack(spacing: 14) {
                Image(systemName: revealSensitive ? "lock.open.fill" : "lock.shield.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(accent.primary)
                Text(revealSensitive ? raw : masked)
                    .font(.system(size: 18, weight: .semibold, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                Text(L("ql.sensitiveProtected", kind.title))
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color.quiet)
                Button(revealSensitive ? L("ql.hideOriginal") : L("ql.showOriginal")) {
                    revealSensitive.toggle()
                }
                .controlSize(.small)
            }
            .padding(24)
        case .web, .unavailable:
            Text(L("ql.cannotPreview"))
                .font(.system(size: 13))
                .foregroundStyle(Color.quiet)
        }
    }

    @ViewBuilder
    private func filesQuickLookBody(_ urls: [URL]) -> some View {
        let safeIndex = min(max(0, selectedFileIndex), max(0, urls.count - 1))
        let activeURL = urls.indices.contains(safeIndex) ? urls[safeIndex] : nil
        let exists = activeURL.map { FileManager.default.fileExists(atPath: $0.path) } ?? false

        VStack(spacing: 0) {
            if urls.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(urls.enumerated()), id: \.offset) { idx, fileURL in
                            let selected = idx == safeIndex
                            Button { selectedFileIndex = idx } label: {
                                HStack(spacing: 5) {
                                    Image(nsImage: NSWorkspace.shared.icon(forFile: fileURL.path))
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 14, height: 14)
                                    Text(fileURL.lastPathComponent)
                                        .font(.system(size: 11, weight: selected ? .semibold : .regular))
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .foregroundStyle(selected ? accent.primary : Color.ink)
                                .background(selected ? accent.wash : Color.primary.opacity(0.045),
                                            in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(selected ? accent.border : .clear, lineWidth: 0.75)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
                Divider().opacity(0.5)
            }

            if let fileURL = activeURL {
                HStack(spacing: 9) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: fileURL.path))
                        .resizable()
                        .scaledToFit()
                        .frame(width: 22, height: 22)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(fileURL.lastPathComponent)
                            .font(.system(size: 12, weight: .semibold))
                            .lineLimit(1)
                        Text(fileURL.path)
                            .font(.system(size: 10))
                            .foregroundStyle(Color.quiet)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer(minLength: 6)
                    if let size = fileByteSize(fileURL) {
                        Text(size)
                            .font(.system(size: 10.5))
                            .monospacedDigit()
                            .foregroundStyle(Color.quiet)
                    }
                    Button {
                        model.openAddress(fileURL)
                    } label: {
                        Image(systemName: "folder")
                            .font(.system(size: 12))
                            .foregroundStyle(Color.quiet)
                    }
                    .buttonStyle(ClipboardActionStyle())
                    .help(L("ql.revealInFinder"))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color.primary.opacity(0.025))

                Divider().opacity(0.5)

                if exists {
                    NativeFileQuickLookView(url: fileURL)
                        .id(fileURL)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "doc.questionmark")
                            .font(.system(size: 26))
                            .foregroundStyle(Color.quiet)
                        Text(L("ql.cannotPreview"))
                            .font(.system(size: 12.5))
                            .foregroundStyle(Color.quiet)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }

    private func colorPreview(_ nsColor: NSColor, raw: String) -> some View {
        let srgb = nsColor.usingColorSpace(.sRGB) ?? nsColor
        let r = Int((srgb.redComponent * 255).rounded())
        let g = Int((srgb.greenComponent * 255).rounded())
        let b = Int((srgb.blueComponent * 255).rounded())
        let hex = String(format: "#%02X%02X%02X", r, g, b)
        return VStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(nsColor: srgb))
                .frame(width: 150, height: 96)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                )
                .shadow(color: Color(nsColor: srgb).opacity(0.28), radius: 14, y: 6)
            VStack(spacing: 5) {
                Text(raw.trimmed)
                    .font(.system(size: 16, weight: .semibold, design: .monospaced))
                    .textSelection(.enabled)
                Text("HEX \(hex)  ·  RGB(\(r), \(g), \(b))")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(Color.quiet)
                    .textSelection(.enabled)
            }
        }
        .padding(24)
    }

    private var footerBar: some View {
        HStack(spacing: 8) {
            Text(footerMetadata)
                .font(.system(size: 10.5))
                .foregroundStyle(Color.quiet)
                .lineLimit(1)
            Spacer(minLength: 4)
            if case let .text(text, _, _) = detail, text.contains(where: \.isNewline) {
                Button(L("ql.btn.mergeLines")) {
                    model.copyMergedLines(clip)
                    close()
                }
                .controlSize(.small)
                .help(L("ql.btn.mergeLines.help"))
            }
            Button(L("common.copy")) {
                model.copyClip(clip)
                close()
            }
            .controlSize(.small)
            if !model.data.stack.contains(clip.id) {
                Button(L("ql.btn.queueTop")) {
                    model.queueClip(clip)
                }
                .controlSize(.small)
            }
            if let paste {
                Button(L("ql.btn.pasteNow")) {
                    close()
                    paste(clip)
                }
                .buttonStyle(.borderedProminent)
                .tint(accent.buttonFill)
                .controlSize(.small)
            }
        }
        .padding(.horizontal, 13)
        .frame(height: 40)
    }

    private var footerMetadata: String {
        switch detail {
        case .web:
            return L("ql.footer.web")
        case let .text(text, _, _):
            let lines = text.split(whereSeparator: \.isNewline).count
            return L("ql.footer.text", text.count, max(1, lines))
        case let .image(_, size):
            if let size { return L("ql.footer.imageSize", Int(size.width), Int(size.height)) }
            return L("ql.footer.image")
        case .files(let urls):
            return L("ql.footer.files", urls.count)
        case .sensitive:
            return L("ql.footer.sensitive")
        default:
            return L("ql.footer.default")
        }
    }

    private func fileByteSize(_ url: URL) -> String? {
        guard let values = try? url.resourceValues(forKeys: [.fileSizeKey]),
              let bytes = values.fileSize else { return nil }
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }
}
