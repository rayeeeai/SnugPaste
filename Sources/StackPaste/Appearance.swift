import AppKit
import SwiftUI

// MARK: - Accent Palette Environment

enum AccentTheme: String, Codable, CaseIterable, Identifiable {
    case apricot, system, sage, sky

    var id: Self { self }

    var title: String {
        switch self {
        case .apricot: return L("accent.apricot")
        case .system: return L("accent.system")
        case .sage: return L("accent.sage")
        case .sky: return L("accent.sky")
        }
    }

    var primary: Color {
        switch self {
        case .apricot: return .adaptive(0xD4652A, 0xF39B62)
        case .system: return Color.accentColor
        case .sage: return .adaptive(0x2D7A62, 0x6EC5A5)
        case .sky: return .adaptive(0x0A7AFF, 0x52A7FF)
        }
    }

    var wash: Color {
        switch self {
        case .apricot: return .adaptive(0xFCEEE4, 0x3D2B1F)
        case .system: return Color.accentColor.opacity(0.14)
        case .sage: return .adaptive(0xE6F3EE, 0x223A32)
        case .sky: return .adaptive(0xE7F2FF, 0x1E3247)
        }
    }

    var border: Color {
        switch self {
        case .apricot: return .adaptive(0xF3CEB4, 0x64432E)
        case .system: return Color.accentColor.opacity(0.32)
        case .sage: return .adaptive(0xC2E2D6, 0x3B6456)
        case .sky: return .adaptive(0xBDD9FF, 0x355C85)
        }
    }

    var buttonFill: Color {
        switch self {
        case .apricot: return .adaptive(0xD96B2F, 0xE07B42)
        case .system: return Color.accentColor
        case .sage: return .adaptive(0x2F7E66, 0x3E967B)
        case .sky: return .adaptive(0x007AFF, 0x258CFF)
        }
    }

    var swatch: Color {
        switch self {
        case .apricot: return Color(red: 0.85, green: 0.42, blue: 0.19)
        case .system: return Color.accentColor
        case .sage: return Color(red: 0.18, green: 0.49, blue: 0.39)
        case .sky: return Color(red: 0.04, green: 0.48, blue: 1.0)
        }
    }

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: raw) ?? .apricot
    }
}

private struct WoolAccentKey: EnvironmentKey {
    static let defaultValue: AccentTheme = .apricot
}

extension EnvironmentValues {
    var woolAccent: AccentTheme {
        get { self[WoolAccentKey.self] }
        set { self[WoolAccentKey.self] = newValue }
    }
}

// MARK: - Native Apple Semantic Colors

extension Color {
    static let canvas = Color(nsColor: .windowBackgroundColor)
    static let sidebar = Color(nsColor: .underPageBackgroundColor)
    static let surface = Color(nsColor: .controlBackgroundColor)
    static let ink = Color(nsColor: .labelColor)
    static let quiet = Color(nsColor: .secondaryLabelColor)
    static let subtle = Color(nsColor: .tertiaryLabelColor)
    static let line = Color(nsColor: .separatorColor)

    // Default warm apricot accents (prefer reading @Environment(\.woolAccent) inside views)
    static let accentInk = AccentTheme.apricot.primary
    static let accentWash = AccentTheme.apricot.wash
    static let accentLine = AccentTheme.apricot.border
    static let buttonInk = AccentTheme.apricot.buttonFill

    static func adaptive(_ light: UInt32, _ dark: UInt32, alpha: CGFloat = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
                           green: CGFloat((hex >> 8) & 255) / 255,
                           blue: CGFloat(hex & 255) / 255, alpha: alpha)
        })
    }
}

extension ClipboardKind {
    var badgeTint: Color {
        switch self {
        case .text: return Color(nsColor: .secondaryLabelColor)
        case .link: return Color(nsColor: .systemBlue)
        case .email: return Color(nsColor: .systemTeal)
        case .code: return Color(nsColor: .systemIndigo)
        case .color: return Color(nsColor: .systemPink)
        case .image: return Color(nsColor: .systemPurple)
        case .file: return Color(nsColor: .systemCyan)
        case .phone, .identity, .bank: return Color(nsColor: .systemOrange)
        case .other: return Color(nsColor: .secondaryLabelColor)
        }
    }
}

// MARK: - Native Vibrancy Surfaces

struct FrostedSurface: View {
    var material: NSVisualEffectView.Material = .popover
    var tint: Color = .clear
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            if reduceTransparency {
                Color(nsColor: .windowBackgroundColor)
            } else {
                VisualEffectBackdrop(material: material, blendingMode: .behindWindow)
                if tint != .clear { tint }
            }
        }
    }
}

struct VisualEffectBackdrop: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
        view.blendingMode = blendingMode
        view.state = material == .popover || material == .hudWindow ? .active : .followsWindowActiveState
    }
}

// MARK: - Button Styles & Shared Controls

struct ClipboardActionStyle: ButtonStyle {
    var cornerRadius: CGFloat = 6
    func makeBody(configuration: Configuration) -> some View {
        HoverContent(configuration: configuration, cornerRadius: cornerRadius)
    }

    private struct HoverContent: View {
        let configuration: ButtonStyle.Configuration
        let cornerRadius: CGFloat
        @ViewState private var hovered = false
        var body: some View {
            configuration.label
                .padding(4)
                .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .background(
                    Color.primary.opacity(configuration.isPressed ? 0.13 : hovered ? 0.065 : 0),
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
                .onHover { hovered = $0 }
        }
    }
}

struct ModeSelector: View {
    let selection: PasteMode
    let select: (PasteMode) -> Void
    var compact: Bool = false
    @Environment(\.woolAccent) private var accent

    var body: some View {
        HStack(spacing: 2) {
            ForEach(PasteMode.allCases) { mode in
                let selected = selection == mode
                Button {
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) { select(mode) }
                } label: {
                    HStack(spacing: compact ? 4 : 5) {
                        Image(nsImage: MenuArtwork.emblem(mode))
                            .resizable()
                            .scaledToFit()
                            .frame(width: compact ? 16 : 18, height: compact ? 14 : 15)
                            .accessibilityHidden(true)
                        Text(mode.title)
                            .font(.system(size: compact ? 11 : 12, weight: selected ? .semibold : .medium))
                            .fixedSize()
                    }
                    .foregroundStyle(selected ? Color.ink : Color.quiet)
                    .padding(.horizontal, compact ? 8 : 10)
                    .frame(height: compact ? 24 : 26)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: compact ? 6 : 7, style: .continuous)
                                .fill(Color(nsColor: .controlBackgroundColor))
                                .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
                                .overlay(
                                    RoundedRectangle(cornerRadius: compact ? 6 : 7, style: .continuous)
                                        .strokeBorder(accent.border.opacity(0.65), lineWidth: 0.75)
                                )
                        }
                    }
                    .contentShape(RoundedRectangle(cornerRadius: compact ? 6 : 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(2.5)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: compact ? 8 : 9, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L("a11y.pasteMode"))
    }
}

struct PasteUsesLabel: View {
    let count: Int
    @Environment(\.woolAccent) private var accent

    var body: some View {
        Text("×\(count)")
            .monospacedDigit()
            .font(.system(size: 10, weight: .semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(accent.primary)
            .background(accent.wash, in: Capsule())
            .help(L("uses.remaining", count))
            .accessibilityLabel(L("uses.remaining", count))
    }
}

struct CopyCountBadge: View {
    let count: Int

    var body: some View {
        Text(L("copies.count", count))
            .monospacedDigit()
            .font(.system(size: 9.5, weight: .medium))
            .padding(.horizontal, 6)
            .padding(.vertical, 1.5)
            .foregroundStyle(Color.quiet)
            .background(Color.primary.opacity(0.065), in: Capsule())
            .help(L("copies.mergedHelp", count))
            .accessibilityLabel(L("copies.a11y", count))
    }
}

struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
    }
}

struct ClipCopyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.68 : 1)
    }
}

// MARK: - Redesigned Apple-Native Menu Bar Icon & Cute In-App Emblem

@MainActor
enum MenuArtwork {
    private struct SheepGeometry {
        let wool: CGPath
        let leftEar: CGPath
        let rightEar: CGPath
        let forelock: CGPath
        let eyes: [CGRect]
        let mouth: CGPath
        let blush: [CGRect]
    }

    private struct StatusKey: Hashable {
        let mode: PasteMode
        let style: MenuBarIconStyle
        let angle: Int
    }

    private static let statusSize = CGSize(width: 22, height: 18)
    private static let emblemSize = CGSize(width: 26, height: 22)
    private static let statusGeometry = Dictionary(uniqueKeysWithValues: PasteMode.allCases.map {
        ($0, buildGeometry($0, canvas: statusSize, targetWidth: 18.0, targetHeight: 14.6))
    })
    private static let emblemGeometry = Dictionary(uniqueKeysWithValues: PasteMode.allCases.map {
        ($0, buildGeometry($0, canvas: emblemSize, targetWidth: 21.8, targetHeight: 17.8))
    })
    private static var renderedStatus: [StatusKey: NSImage] = [:]
    private static var renderedEmblem: [PasteMode: NSImage] = [:]
    private static var bundledResources: [String: NSImage] = [:]

    private static func bundledIcon(_ name: String) -> NSImage? {
        if let cached = bundledResources[name] { return cached }
        guard let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "MenuIcons")
                ?? Bundle.main.url(forResource: name, withExtension: "png"),
              let img = NSImage(contentsOf: url) else { return nil }
        bundledResources[name] = img
        return img
    }

    /// Apple-native monochrome template icon for the macOS menu bar supporting all 5 customizable styles.
    static func image(_ mode: PasteMode, style: MenuBarIconStyle = .sheepOutline, clockwise angle: Int = 0) -> NSImage {
        let key = StatusKey(mode: mode, style: style, angle: angle)
        if let cached = renderedStatus[key] { return cached }

        let image: NSImage
        switch style {
        case .sheepOutline:
            let name = mode == .stack ? "SheepStackOutline" : "SheepClassicOutline"
            if let source = bundledIcon(name) {
                image = renderTemplateBitmap(source, targetHeight: mode == .stack ? 16.5 : 16.0, clockwise: angle)
            } else {
                image = renderFallbackVector(mode, solidStack: false, clockwise: angle)
            }

        case .sheepFilled:
            let name = mode == .stack ? "SheepStackSolid" : "SheepClassicOutline"
            if let source = bundledIcon(name) {
                image = renderTemplateBitmap(source, targetHeight: mode == .stack ? 16.5 : 16.0, clockwise: angle)
            } else {
                image = renderFallbackVector(mode, solidStack: true, clockwise: angle)
            }

        case .sfStack:
            let symbol = mode == .stack ? "square.stack.3d.up.fill" : "square.stack.3d.up"
            image = renderSymbol(symbol, pointSize: 14.5, clockwise: angle)

        case .sfClipboard:
            let symbol = mode == .stack ? "list.clipboard.fill" : "clipboard"
            image = renderSymbol(symbol, pointSize: 14.5, clockwise: angle)

        case .sfCards:
            let symbol = mode == .stack ? "rectangle.stack.fill" : "rectangle.stack"
            image = renderSymbol(symbol, pointSize: 14.0, clockwise: angle)
        }

        image.isTemplate = true
        image.accessibilityDescription = "\(mode.title) · \(style.title)"
        renderedStatus[key] = image
        return image
    }

    private static func renderTemplateBitmap(_ source: NSImage, targetHeight: CGFloat, clockwise angle: Int) -> NSImage {
        let aspect = source.size.height > 0 ? source.size.width / source.size.height : 1.25
        let drawH = min(targetHeight, statusSize.height)
        let drawW = min(statusSize.width, drawH * aspect)
        let finalH = drawW / max(0.1, aspect)
        let canvas = CGSize(width: max(statusSize.width, ceil(drawW) + 2), height: statusSize.height)
        let img = NSImage(size: canvas, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.saveGState()
            defer { ctx.restoreGState() }
            NSGraphicsContext.current?.imageInterpolation = .high
            ctx.translateBy(x: rect.midX, y: rect.midY)
            if angle != 0 { ctx.rotate(by: -CGFloat(angle) * .pi / 180) }
            let drawRect = NSRect(x: -drawW / 2, y: -finalH / 2, width: drawW, height: finalH)
            source.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1)
            return true
        }
        img.isTemplate = true
        return img
    }

    private static func renderSymbol(_ name: String, pointSize: CGFloat, clockwise angle: Int) -> NSImage {
        let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .medium)
        let raw = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(config)
        let img = NSImage(size: statusSize, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext, let raw else { return false }
            ctx.saveGState()
            defer { ctx.restoreGState() }
            ctx.translateBy(x: rect.midX, y: rect.midY)
            if angle != 0 { ctx.rotate(by: -CGFloat(angle) * .pi / 180) }
            let drawRect = NSRect(x: -raw.size.width / 2, y: -raw.size.height / 2,
                                  width: raw.size.width, height: raw.size.height)
            raw.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1)
            return true
        }
        img.isTemplate = true
        return img
    }

    private static func renderFallbackVector(_ mode: PasteMode, solidStack: Bool, clockwise angle: Int) -> NSImage {
        let art = statusGeometry[mode]
        let image = NSImage(size: statusSize, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext, let art else { return false }
            ctx.saveGState()
            defer { ctx.restoreGState() }
            ctx.translateBy(x: rect.midX, y: rect.midY)
            ctx.rotate(by: -CGFloat(angle) * .pi / 180)
            ctx.scaleBy(x: rect.width / statusSize.width, y: -rect.height / statusSize.height)
            ctx.translateBy(x: -statusSize.width / 2, y: -statusSize.height / 2)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)

            if mode == .stack && solidStack {
                ctx.setFillColor(NSColor.black.cgColor)
                for ear in [art.leftEar, art.rightEar] {
                    ctx.addPath(ear)
                    ctx.fillPath()
                }
                ctx.addPath(art.wool)
                ctx.fillPath()
                ctx.setBlendMode(.clear)
                ctx.setStrokeColor(NSColor.black.cgColor)
                ctx.setFillColor(NSColor.black.cgColor)
                for eye in art.eyes { ctx.fillEllipse(in: eye) }
                ctx.setLineWidth(0.96)
                ctx.addPath(art.mouth)
                ctx.strokePath()
                ctx.setLineWidth(0.94)
                ctx.addPath(art.forelock)
                ctx.strokePath()
            } else {
                ctx.setStrokeColor(NSColor.black.cgColor)
                ctx.setFillColor(NSColor.black.cgColor)
                ctx.setLineWidth(1.38)
                for ear in [art.leftEar, art.rightEar] {
                    ctx.addPath(ear)
                    ctx.strokePath()
                }
                ctx.saveGState()
                ctx.setBlendMode(.clear)
                ctx.addPath(art.wool)
                ctx.fillPath()
                ctx.restoreGState()
                ctx.addPath(art.wool)
                ctx.strokePath()
                for eye in art.eyes { ctx.fillEllipse(in: eye) }
                ctx.setLineWidth(1.02)
                ctx.addPath(art.mouth)
                ctx.strokePath()
                ctx.setLineWidth(0.95)
                ctx.addPath(art.forelock)
                ctx.strokePath()
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    /// Warm colored sheep emblem used inside the app UI (popover header, sidebar, mode switcher, HUD).
    /// Prefers the bundled warm emblem derived from the original cute Stack.png / Classic.png artwork.
    static func emblem(_ mode: PasteMode) -> NSImage {
        if let cached = renderedEmblem[mode] { return cached }
        let name = mode == .stack ? "SheepStackEmblem" : "SheepClassicEmblem"
        if let source = bundledIcon(name) {
            let aspect = source.size.height > 0 ? source.size.width / source.size.height : 1.25
            let targetH = emblemSize.height - 2
            let drawW = min(emblemSize.width, targetH * aspect)
            let drawH = drawW / max(0.1, aspect)
            let img = NSImage(size: emblemSize, flipped: false) { rect in
                NSGraphicsContext.current?.imageInterpolation = .high
                let drawRect = NSRect(x: rect.midX - drawW / 2, y: rect.midY - drawH / 2, width: drawW, height: drawH)
                source.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1)
                return true
            }
            img.isTemplate = false
            img.accessibilityDescription = mode.title
            renderedEmblem[mode] = img
            return img
        }
        let art = emblemGeometry[mode]
        let image = NSImage(size: emblemSize, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext, let art else { return false }
            ctx.saveGState()
            defer { ctx.restoreGState() }
            ctx.translateBy(x: rect.midX, y: rect.midY)
            ctx.scaleBy(x: rect.width / emblemSize.width, y: -rect.height / emblemSize.height)
            ctx.translateBy(x: -emblemSize.width / 2, y: -emblemSize.height / 2)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)

            let cocoa = CGColor(red: 0.42, green: 0.27, blue: 0.21, alpha: 1)
            let woolFill = CGColor(red: 1.0, green: 0.97, blue: 0.92, alpha: 1)
            let earFill = mode == .stack
                ? CGColor(red: 0.95, green: 0.65, blue: 0.45, alpha: 1)
                : CGColor(red: 0.96, green: 0.74, blue: 0.73, alpha: 1)
            let blushFill = CGColor(red: 0.96, green: 0.61, blue: 0.56, alpha: 0.72)

            ctx.setStrokeColor(cocoa)
            ctx.setLineWidth(1.25)
            ctx.setFillColor(earFill)
            for ear in [art.leftEar, art.rightEar] {
                ctx.addPath(ear)
                ctx.drawPath(using: .fillStroke)
            }

            ctx.setFillColor(woolFill)
            ctx.addPath(art.wool)
            ctx.drawPath(using: .fillStroke)

            ctx.setFillColor(blushFill)
            for cheek in art.blush { ctx.fillEllipse(in: cheek) }

            ctx.setFillColor(cocoa)
            for eye in art.eyes { ctx.fillEllipse(in: eye) }

            ctx.setLineWidth(1.1)
            ctx.addPath(art.mouth)
            ctx.strokePath()
            ctx.setLineWidth(1.0)
            ctx.addPath(art.forelock)
            ctx.strokePath()
            return true
        }
        image.isTemplate = false
        image.accessibilityDescription = mode.title
        renderedEmblem[mode] = image
        return image
    }

    private static func buildGeometry(_ mode: PasteMode, canvas: CGSize, targetWidth: CGFloat, targetHeight: CGFloat) -> SheepGeometry {
        // Fluffy wool cloud silhouette in canonical 24x22 coordinate space
        let wool = CGMutablePath()
        func m(_ p: CGMutablePath, _ x: CGFloat, _ y: CGFloat) { p.move(to: CGPoint(x: x, y: y)) }
        func c(_ p: CGMutablePath, _ x: CGFloat, _ y: CGFloat, _ c1x: CGFloat, _ c1y: CGFloat, _ c2x: CGFloat, _ c2y: CGFloat) {
            p.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: c1x, y: c1y), control2: CGPoint(x: c2x, y: c2y))
        }

        m(wool, 12, 4.4)
        c(wool, 7.6, 5.5, 10.1, 3.2, 8.3, 4.1)
        c(wool, 5.0, 8.2, 5.9, 5.4, 5.0, 6.8)
        c(wool, 4.8, 11.6, 3.9, 9.4, 3.85, 10.7)
        c(wool, 6.0, 14.9, 4.1, 13.0, 4.9, 14.5)
        c(wool, 9.5, 17.2, 6.4, 16.6, 7.9, 17.7)
        c(wool, 14.5, 17.2, 10.8, 18.2, 13.2, 18.2)
        c(wool, 18.0, 14.9, 16.1, 17.7, 17.6, 16.6)
        c(wool, 19.2, 11.6, 19.1, 14.5, 19.9, 13.0)
        c(wool, 19.0, 8.2, 20.15, 10.7, 20.1, 9.4)
        c(wool, 16.4, 5.5, 19.0, 6.8, 18.1, 5.4)
        c(wool, 12, 4.4, 15.7, 4.1, 13.9, 3.2)
        wool.closeSubpath()

        let leftEar = CGMutablePath()
        switch mode {
        case .stack:
            // Expressive perky upright ears
            m(leftEar, 7.8, 5.7)
            c(leftEar, 4.1, 2.3, 6.6, 3.9, 5.2, 2.1)
            c(leftEar, 2.3, 5.9, 2.3, 2.5, 2.1, 4.6)
            c(leftEar, 4.9, 9.2, 2.5, 7.4, 3.7, 8.8)
            leftEar.closeSubpath()
        case .classic:
            // Soft relaxed droopy lamb ears sweeping outward & gently down
            m(leftEar, 5.5, 7.6)
            c(leftEar, 1.3, 12.6, 2.7, 8.2, 0.9, 10.6)
            c(leftEar, 5.5, 14.5, 1.8, 14.6, 3.8, 15.3)
            leftEar.closeSubpath()
        }
        var mirror = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 24, ty: 0)
        let rightEar = leftEar.copy(using: &mirror) ?? leftEar

        let forelock = CGMutablePath()
        m(forelock, 9.7, 7.55)
        c(forelock, 12.0, 8.05, 10.2, 8.6, 11.3, 8.7)
        c(forelock, 14.3, 7.55, 12.7, 8.7, 13.8, 8.6)

        let mouth = CGMutablePath()
        m(mouth, 10.45, 13.35)
        c(mouth, 12.0, 13.0, 10.9, 14.1, 11.65, 13.85)
        c(mouth, 13.55, 13.35, 12.35, 13.85, 13.1, 14.1)

        let rawEyes = [
            CGRect(x: 7.55, y: 10.55, width: 1.85, height: 1.9),
            CGRect(x: 14.6, y: 10.55, width: 1.85, height: 1.9)
        ]
        let rawBlush = [
            CGRect(x: 6.4, y: 12.35, width: 2.5, height: 1.5),
            CGRect(x: 15.1, y: 12.35, width: 2.5, height: 1.5)
        ]

        let bounds = wool.boundingBoxOfPath.union(leftEar.boundingBoxOfPath).union(rightEar.boundingBoxOfPath)
        let scale = min(targetWidth / bounds.width, targetHeight / bounds.height)
        let tx = (canvas.width - bounds.width * scale) / 2 - bounds.minX * scale
        let ty = (canvas.height - bounds.height * scale) / 2 - bounds.minY * scale
        var fit = CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: tx, ty: ty)

        func fitted(_ path: CGPath) -> CGPath { path.copy(using: &fit) ?? path }
        func fittedRect(_ rect: CGRect) -> CGRect { rect.applying(fit) }

        return SheepGeometry(
            wool: fitted(wool),
            leftEar: fitted(leftEar),
            rightEar: fitted(rightEar),
            forelock: fitted(forelock),
            eyes: rawEyes.map(fittedRect),
            mouth: fitted(mouth),
            blush: rawBlush.map(fittedRect)
        )
    }
}
