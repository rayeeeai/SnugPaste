import AppKit
import Carbon.HIToolbox
import SwiftUI

enum PetPlacement: String, Codable, CaseIterable, Identifiable {
    case floating, desktop
    var id: Self { self }
    var title: String { self == .floating ? L("pet.placement.floating") : L("pet.placement.desktop") }

    var level: NSWindow.Level {
        switch self {
        case .floating: return .floating
        case .desktop: return NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        }
    }

    var behavior: NSWindow.CollectionBehavior {
        switch self {
        case .floating: return [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        case .desktop: return [.canJoinAllSpaces, .stationary, .ignoresCycle]
        }
    }
}

enum WorkspaceTheme: String, Codable, CaseIterable, Identifiable {
    case native, paper, mist, sheep

    var id: Self { self }

    var title: String {
        switch self {
        case .native: return L("theme.native")
        case .paper: return L("theme.paper")
        case .mist: return L("theme.mist")
        case .sheep: return L("theme.sheep")
        }
    }

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        switch raw {
        case "native": self = .native
        case "paper", "apricot", "solid": self = .paper
        case "mist": self = .mist
        case "sheep": self = .sheep
        default: self = .native
        }
    }

    var pageColor: Color {
        switch self {
        case .native: return .adaptive(0xF6F6F7, 0x1E1E20)
        case .paper: return .adaptive(0xFAF8F4, 0x201E1B)
        case .mist: return .adaptive(0xF2F5FA, 0x1C2128)
        case .sheep: return .adaptive(0xFDF8F2, 0x221E1A)
        }
    }

    var cardColor: Color {
        switch self {
        case .native: return .adaptive(0xFFFFFF, 0x28282B)
        case .paper: return .adaptive(0xFFFEFC, 0x2A2723)
        case .mist: return .adaptive(0xFFFFFF, 0x252B34)
        case .sheep: return .adaptive(0xFFFFFF, 0x2C2621)
        }
    }

    var sidebarTint: Color {
        switch self {
        case .native: return .clear
        case .paper: return .adaptive(0xF5EFE4, 0x24201A, alpha: 0.24)
        case .mist: return .adaptive(0xE3ECF7, 0x1A222E, alpha: 0.24)
        case .sheep: return .adaptive(0xF9EAE0, 0x2B211B, alpha: 0.28)
        }
    }

    var previewSidebar: Color {
        switch self {
        case .native: return .adaptive(0xECECED, 0x2A2A2D)
        case .paper: return .adaptive(0xF1EDE5, 0x2A2722)
        case .mist: return .adaptive(0xE6EDF6, 0x252C36)
        case .sheep: return .adaptive(0xF5E9E0, 0x312721)
        }
    }
}

enum PopoverShortcutPreset: String, Codable, CaseIterable, Identifiable {
    case ctrlOptV, shiftCmdV, optCmdV, off

    var id: Self { self }

    var title: String {
        switch self {
        case .ctrlOptV: return "⌃⌥V"
        case .shiftCmdV: return "⇧⌘V"
        case .optCmdV: return "⌥⌘V"
        case .off: return L("shortcut.off")
        }
    }

    var keyCode: CGKeyCode? { self == .off ? nil : CGKeyCode(kVK_ANSI_V) }

    var flags: CGEventFlags? {
        switch self {
        case .ctrlOptV: return [.maskControl, .maskAlternate]
        case .shiftCmdV: return [.maskShift, .maskCommand]
        case .optCmdV: return [.maskAlternate, .maskCommand]
        case .off: return nil
        }
    }

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: raw) ?? .ctrlOptV
    }
}

enum ModeShortcutPreset: String, Codable, CaseIterable, Identifiable {
    case ctrlOptS, shiftOptS, ctrlOptM, off

    var id: Self { self }

    var title: String {
        switch self {
        case .ctrlOptS: return "⌃⌥S"
        case .shiftOptS: return "⇧⌥S"
        case .ctrlOptM: return "⌃⌥M"
        case .off: return L("shortcut.off")
        }
    }

    var keyCode: CGKeyCode? {
        switch self {
        case .ctrlOptS, .shiftOptS: return CGKeyCode(kVK_ANSI_S)
        case .ctrlOptM: return CGKeyCode(kVK_ANSI_M)
        case .off: return nil
        }
    }

    var flags: CGEventFlags? {
        switch self {
        case .ctrlOptS, .ctrlOptM: return [.maskControl, .maskAlternate]
        case .shiftOptS: return [.maskShift, .maskAlternate]
        case .off: return nil
        }
    }

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: raw) ?? .ctrlOptS
    }
}

struct PetMotionPreferences: Codable, Equatable {
    static let intervalRange = 5...300
    var activities = Set(PetActivity.allCases)
    var intervalSeconds = 20

    var interval: Int { min(Self.intervalRange.upperBound, max(Self.intervalRange.lowerBound, intervalSeconds)) }
}

enum MenuBarIconStyle: String, Codable, CaseIterable, Identifiable {
    case sheepOutline, sheepFilled, sfStack, sfClipboard, sfCards

    var id: Self { self }

    var title: String {
        switch self {
        case .sheepOutline: return L("menubarStyle.sheepOutline")
        case .sheepFilled: return L("menubarStyle.sheepFilled")
        case .sfStack: return L("menubarStyle.sfStack")
        case .sfClipboard: return L("menubarStyle.sfClipboard")
        case .sfCards: return L("menubarStyle.sfCards")
        }
    }

    var shortLabel: String {
        switch self {
        case .sheepOutline: return L("menubarStyle.sheepOutline.short")
        case .sheepFilled: return L("menubarStyle.sheepFilled.short")
        case .sfStack: return L("menubarStyle.sfStack.short")
        case .sfClipboard: return L("menubarStyle.sfClipboard.short")
        case .sfCards: return L("menubarStyle.sfCards.short")
        }
    }

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: raw) ?? .sheepOutline
    }
}

struct DisplayPreferences: Codable, Equatable {
    var language: AppLanguage = .system
    var petPlacement: PetPlacement = .floating
    var theme: WorkspaceTheme = .native
    var accent: AccentTheme = .apricot
    var menuBarIconStyle: MenuBarIconStyle = .sheepOutline
    var showStackCountInMenuBar: Bool = true
    var globalShortcutsEnabled: Bool = true
    var popoverShortcut: PopoverShortcutPreset = .ctrlOptV
    var modeShortcut: ModeShortcutPreset = .ctrlOptS
    var undoShortcutEnabled: Bool = true
    var petMotion = PetMotionPreferences()

    var pageColor: Color { theme.pageColor }
    var cardColor: Color { theme.cardColor }
    var edge: Color { Color.primary.opacity(0.085) }
}

extension DisplayPreferences {
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        language = try box.decodeIfPresent(AppLanguage.self, forKey: .language) ?? .system
        petPlacement = try box.decodeIfPresent(PetPlacement.self, forKey: .petPlacement) ?? .floating
        theme = try box.decodeIfPresent(WorkspaceTheme.self, forKey: .theme) ?? .native
        accent = try box.decodeIfPresent(AccentTheme.self, forKey: .accent) ?? .apricot
        menuBarIconStyle = try box.decodeIfPresent(MenuBarIconStyle.self, forKey: .menuBarIconStyle) ?? .sheepOutline
        showStackCountInMenuBar = try box.decodeIfPresent(Bool.self, forKey: .showStackCountInMenuBar) ?? true
        globalShortcutsEnabled = try box.decodeIfPresent(Bool.self, forKey: .globalShortcutsEnabled) ?? true
        popoverShortcut = try box.decodeIfPresent(PopoverShortcutPreset.self, forKey: .popoverShortcut) ?? .ctrlOptV
        modeShortcut = try box.decodeIfPresent(ModeShortcutPreset.self, forKey: .modeShortcut) ?? .ctrlOptS
        undoShortcutEnabled = try box.decodeIfPresent(Bool.self, forKey: .undoShortcutEnabled) ?? true
        petMotion = try box.decodeIfPresent(PetMotionPreferences.self, forKey: .petMotion) ?? PetMotionPreferences()
    }
}

// MARK: - Apple System Settings Style Preferences View

struct WorkspaceSettings: View {
    @ObservedObject var model: ClipboardModel
    let desktopSettingsRequest: UUID?
    let requestAccess: () -> Void
    let transfer: (ArchiveAction) -> Void
    @Environment(\.woolAccent) private var accent
    @ViewState private var newDelimiter = ""

    var body: some View {
        let petSection = "desktop-pet"
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // 1. Appearance & Language
                    settingsSection(L("prefs.section.appearance")) {
                        settingsRow(L("prefs.language.title"), subtitle: L("prefs.language.subtitle")) {
                            Picker("", selection: Binding(
                                get: { model.displayPreferences.language },
                                set: model.setLanguage
                            )) {
                                ForEach(AppLanguage.allCases) { lang in
                                    Text(lang.title).tag(lang)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: 196)
                        }

                        rowDivider

                        VStack(alignment: .leading, spacing: 10) {
                            Text(L("prefs.theme.title"))
                                .font(.system(size: 13, weight: .medium))
                            HStack(spacing: 10) {
                                ForEach(WorkspaceTheme.allCases) { theme in
                                    let selected = model.displayPreferences.theme == theme
                                    Button { model.setWorkspaceTheme(theme) } label: {
                                        ThemeTile(theme: theme, accent: accent, selected: selected)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(theme.title)
                                    .accessibilityAddTraits(selected ? .isSelected : [])
                                }
                            }
                        }
                        .padding(.vertical, 4)

                        rowDivider

                        settingsRow(L("prefs.accent.title"), subtitle: L("prefs.accent.subtitle")) {
                            HStack(spacing: 10) {
                                ForEach(AccentTheme.allCases) { option in
                                    let selected = model.displayPreferences.accent == option
                                    Button { model.setAccentTheme(option) } label: {
                                        VStack(spacing: 4) {
                                            ZStack {
                                                if option == .system {
                                                    Circle()
                                                        .fill(AngularGradient(
                                                            colors: [.blue, .purple, .pink, .orange, .yellow, .green, .blue],
                                                            center: .center
                                                        ))
                                                        .frame(width: 20, height: 20)
                                                } else {
                                                    Circle()
                                                        .fill(option.swatch)
                                                        .frame(width: 20, height: 20)
                                                }
                                                if selected {
                                                    Circle()
                                                        .strokeBorder(Color(nsColor: .controlBackgroundColor), lineWidth: 2)
                                                        .frame(width: 16, height: 16)
                                                    Circle()
                                                        .strokeBorder(option.swatch.opacity(0.75), lineWidth: 2)
                                                        .frame(width: 25, height: 25)
                                                }
                                            }
                                            .frame(width: 26, height: 26)
                                            Text(option.title)
                                                .font(.system(size: 10, weight: selected ? .semibold : .regular))
                                                .foregroundStyle(selected ? Color.ink : Color.quiet)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(option.title)
                                    .accessibilityAddTraits(selected ? .isSelected : [])
                                }
                            }
                        }

                        rowDivider

                        VStack(alignment: .leading, spacing: 9) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L("prefs.menubarStyle.title"))
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Color.ink)
                                Text(L("prefs.menubarStyle.subtitle"))
                                    .font(.system(size: 11))
                                    .foregroundStyle(Color.quiet)
                            }
                            HStack(spacing: 8) {
                                ForEach(MenuBarIconStyle.allCases) { style in
                                    let selected = model.displayPreferences.menuBarIconStyle == style
                                    Button { model.setMenuBarIconStyle(style) } label: {
                                        VStack(spacing: 6) {
                                            HStack(spacing: 9) {
                                                Image(nsImage: MenuArtwork.image(.stack, style: style))
                                                    .renderingMode(.template)
                                                    .resizable()
                                                    .scaledToFit()
                                                    .frame(width: 22, height: 18)
                                                    .foregroundStyle(selected ? accent.primary : Color.ink)
                                                Rectangle()
                                                    .fill(Color.primary.opacity(0.12))
                                                    .frame(width: 0.75, height: 12)
                                                Image(nsImage: MenuArtwork.image(.classic, style: style))
                                                    .renderingMode(.template)
                                                    .resizable()
                                                    .scaledToFit()
                                                    .frame(width: 22, height: 18)
                                                    .foregroundStyle(selected ? accent.primary.opacity(0.82) : Color.quiet)
                                            }
                                            .frame(height: 26)
                                            Text(style.shortLabel)
                                                .font(.system(size: 10.5, weight: selected ? .semibold : .regular))
                                                .foregroundStyle(selected ? accent.primary : Color.quiet)
                                                .lineLimit(1)
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .padding(.horizontal, 6)
                                        .background(selected ? accent.wash : Color.primary.opacity(0.035),
                                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .strokeBorder(selected ? accent.primary : Color.primary.opacity(0.09),
                                                              lineWidth: selected ? 1.5 : 0.75)
                                        )
                                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(style.title)
                                    .accessibilityAddTraits(selected ? .isSelected : [])
                                }
                            }
                        }
                        .padding(.vertical, 2)

                        rowDivider

                        settingsRow(L("prefs.menubarCount.title"), subtitle: L("prefs.menubarCount.subtitle")) {
                            Toggle("", isOn: Binding(
                                get: { model.displayPreferences.showStackCountInMenuBar },
                                set: model.setShowStackCountInMenuBar
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                        }
                    }

                    // 2. Stack & Mode Isolation
                    settingsSection(L("prefs.section.stack")) {
                        settingsRow(L("prefs.order.title"), subtitle: model.data.stackOrder.detail) {
                            Picker("", selection: Binding(get: { model.data.stackOrder }, set: model.setStackOrder)) {
                                ForEach(StackOrder.allCases) { order in
                                    Text(order.title).tag(order)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(width: 196)
                        }

                        rowDivider

                        settingsRow(L("prefs.switchPolicy.title"), subtitle: model.data.modeSwitchPolicy.detail) {
                            Picker("", selection: Binding(get: { model.data.modeSwitchPolicy }, set: model.setModeSwitchPolicy)) {
                                ForEach(ModeSwitchClipboardPolicy.allCases) { policy in
                                    Text(policy.title).tag(policy)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: 210)
                        }

                        rowDivider

                        settingsRow(L("prefs.dupPolicy.title"), subtitle: model.data.stackDuplicatePolicy.detail) {
                            Picker("", selection: Binding(get: { model.data.stackDuplicatePolicy }, set: model.setStackDuplicatePolicy)) {
                                ForEach(StackDuplicatePolicy.allCases) { policy in
                                    Text(policy.title).tag(policy)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: 224)
                        }

                        rowDivider

                        settingsRow(L("prefs.autoReturn.title"), subtitle: L("prefs.autoReturn.subtitle")) {
                            Toggle("", isOn: Binding(
                                get: { model.data.autoReturnToClassicWhenEmpty },
                                set: model.setAutoReturnToClassic
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                        }

                        rowDivider

                        settingsRow(L("prefs.pasteStyle.title"), subtitle: model.data.pasteTextStyle == .plain ? L("prefs.pasteStyle.plainSub") : L("prefs.pasteStyle.formattedSub")) {
                            Picker("", selection: Binding(get: { model.data.pasteTextStyle }, set: model.setPasteTextStyle)) {
                                ForEach(PasteTextStyle.allCases) { style in
                                    Text(style.title).tag(style)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(width: 210)
                        }

                        rowDivider

                        settingsRow(L("prefs.splitRule.title"), subtitle: model.data.splitRule.detail) {
                            Picker("", selection: Binding(get: { model.data.splitRule }, set: model.setSplitRule)) {
                                ForEach(SplitRule.allCases) { rule in
                                    Text(rule.title).tag(rule)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: 210)
                        }

                        if model.data.splitRule == .custom {
                            VStack(alignment: .leading, spacing: 9) {
                                // Current active delimiter pills (removable)
                                HStack(spacing: 6) {
                                    Text(L("prefs.delim.active"))
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundStyle(Color.quiet)
                                    if model.data.customSplitDelimiters.isEmpty {
                                        Text(L("prefs.delim.empty"))
                                            .font(.system(size: 11))
                                            .foregroundStyle(Color.subtle)
                                    } else {
                                        ScrollView(.horizontal, showsIndicators: false) {
                                            HStack(spacing: 5) {
                                                ForEach(model.data.customSplitDelimiters, id: \.self) { sym in
                                                    HStack(spacing: 4) {
                                                        Text(SplitRule.displayDelimiter(sym))
                                                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                                        Button {
                                                            model.removeCustomSplitDelimiter(sym)
                                                        } label: {
                                                            Image(systemName: "xmark")
                                                                .font(.system(size: 8.5, weight: .bold))
                                                                .opacity(0.75)
                                                        }
                                                        .buttonStyle(.plain)
                                                        .accessibilityLabel(L("prefs.delim.removeA11y", SplitRule.displayDelimiter(sym)))
                                                    }
                                                    .foregroundStyle(accent.primary)
                                                    .padding(.horizontal, 8)
                                                    .padding(.vertical, 3.5)
                                                    .background(accent.wash, in: Capsule())
                                                    .overlay(Capsule().strokeBorder(accent.border, lineWidth: 0.75))
                                                }
                                            }
                                        }
                                    }
                                }

                                // Add new custom symbol input
                                HStack(spacing: 7) {
                                    TextField(L("prefs.delim.placeholder"), text: $newDelimiter)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(size: 12, design: .monospaced))
                                        .frame(width: 248)
                                        .onSubmit {
                                            model.addCustomSplitDelimiter(newDelimiter)
                                            newDelimiter = ""
                                        }
                                    Button(L("common.add")) {
                                        model.addCustomSplitDelimiter(newDelimiter)
                                        newDelimiter = ""
                                    }
                                    .controlSize(.small)
                                    .disabled(newDelimiter.trimmingCharacters(in: .newlines).isEmpty)
                                    Spacer()
                                }

                                // Quick delimiter group presets (one click loads multiple symbols at the same level)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 5) {
                                        Text(L("prefs.delim.groups"))
                                            .font(.system(size: 11))
                                            .foregroundStyle(Color.subtle)
                                        ForEach(SplitRule.quickDelimiterGroups, id: \.label) { group in
                                            let active = Set(model.data.customSplitDelimiters) == Set(group.symbols)
                                                && model.data.customSplitKeepDelimiter == group.keep
                                            Button {
                                                model.setCustomSplitDelimiters(group.symbols, keepDelimiter: group.keep)
                                            } label: {
                                                Text(group.label)
                                                    .font(.system(size: 11, weight: active ? .semibold : .medium))
                                                    .foregroundStyle(active ? accent.primary : Color.quiet)
                                                    .padding(.horizontal, 8)
                                                    .padding(.vertical, 3.5)
                                                    .background(active ? accent.wash : Color.primary.opacity(0.05), in: Capsule())
                                                    .overlay(Capsule().strokeBorder(active ? accent.border : .clear, lineWidth: 0.75))
                                                    .contentShape(Capsule())
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }

                                // Individual quick toggle chips (combine any symbols freely)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 5) {
                                        Text(L("prefs.delim.presets"))
                                            .font(.system(size: 11))
                                            .foregroundStyle(Color.subtle)
                                        ForEach(SplitRule.quickDelimiters, id: \.value) { item in
                                            let active = model.data.customSplitDelimiters.contains(item.value)
                                            Button {
                                                if active { model.removeCustomSplitDelimiter(item.value) }
                                                else { model.addCustomSplitDelimiter(item.value) }
                                            } label: {
                                                Text(item.label)
                                                    .font(.system(size: 11, weight: active ? .semibold : .medium, design: .monospaced))
                                                    .foregroundStyle(active ? accent.primary : Color.quiet)
                                                    .padding(.horizontal, 8)
                                                    .padding(.vertical, 3)
                                                    .background(active ? accent.wash : Color.primary.opacity(0.05), in: Capsule())
                                                    .overlay(Capsule().strokeBorder(active ? accent.border : .clear, lineWidth: 0.75))
                                                    .contentShape(Capsule())
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }

                                Toggle(isOn: Binding(
                                    get: { model.data.customSplitKeepDelimiter },
                                    set: model.setCustomSplitKeepDelimiter
                                )) {
                                    Text(L("prefs.delim.keep"))
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(Color.quiet)
                                }
                                .toggleStyle(.checkbox)
                                .controlSize(.small)
                            }
                            .padding(.top, 2)
                        }
                    }

                    // 3. Global Shortcuts
                    settingsSection(L("prefs.section.shortcuts")) {
                        settingsRow(L("prefs.shortcuts.enable"), subtitle: L("prefs.shortcuts.enableSub")) {
                            Toggle("", isOn: Binding(
                                get: { model.displayPreferences.globalShortcutsEnabled },
                                set: model.setGlobalShortcutsEnabled
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                        }

                        if model.displayPreferences.globalShortcutsEnabled {
                            rowDivider

                            settingsRow(L("prefs.shortcuts.popover"), subtitle: L("prefs.shortcuts.popoverSub")) {
                                Picker("", selection: Binding(
                                    get: { model.displayPreferences.popoverShortcut },
                                    set: model.setPopoverShortcut
                                )) {
                                    ForEach(PopoverShortcutPreset.allCases) { preset in
                                        Text(preset.title).tag(preset)
                                    }
                                }
                                .labelsHidden()
                                .frame(width: 112)
                            }

                            rowDivider

                            settingsRow(L("prefs.shortcuts.mode"), subtitle: L("prefs.shortcuts.modeSub")) {
                                Picker("", selection: Binding(
                                    get: { model.displayPreferences.modeShortcut },
                                    set: model.setModeShortcut
                                )) {
                                    ForEach(ModeShortcutPreset.allCases) { preset in
                                        Text(preset.title).tag(preset)
                                    }
                                }
                                .labelsHidden()
                                .frame(width: 112)
                            }

                            rowDivider

                            settingsRow(L("prefs.shortcuts.undo"), subtitle: L("prefs.shortcuts.undoSub")) {
                                Toggle("", isOn: Binding(
                                    get: { model.displayPreferences.undoShortcutEnabled },
                                    set: model.setUndoShortcutEnabled
                                ))
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .controlSize(.small)
                            }
                        }
                    }

                    // 4. Desktop Pet
                    settingsSection(L("prefs.section.pet")) {
                        settingsRow(L("prefs.pet.show"), subtitle: L("prefs.pet.showSub")) {
                            Toggle("", isOn: Binding(get: { model.data.desktopPet }, set: model.setDesktopPet))
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .controlSize(.small)
                        }

                        rowDivider

                        settingsRow(L("prefs.pet.layer"), subtitle: L("prefs.pet.layerSub")) {
                            Picker("", selection: Binding(get: { model.displayPreferences.petPlacement }, set: model.setPetPlacement)) {
                                ForEach(PetPlacement.allCases) { placement in
                                    Text(placement.title).tag(placement)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(width: 210)
                        }

                        rowDivider

                        settingsRow(L("prefs.pet.size"), subtitle: L("prefs.pet.sizeSub")) {
                            VStack(alignment: .trailing, spacing: 6) {
                                HStack(spacing: 10) {
                                    Slider(value: Binding(get: { model.petScale }, set: model.setPetScale), in: PetSize.range)
                                        .frame(width: 150)
                                        .accessibilityLabel(L("prefs.pet.size"))
                                    Text(model.petScale.formatted(.percent.precision(.fractionLength(0))))
                                        .monospacedDigit()
                                        .font(.system(size: 12))
                                        .foregroundStyle(Color.quiet)
                                        .frame(width: 42, alignment: .trailing)
                                }
                                HStack(spacing: 5) {
                                    ForEach([
                                        (L("prefs.pet.preset.mini"), 0.35),
                                        (L("prefs.pet.preset.small"), 0.60),
                                        (L("prefs.pet.preset.standard"), 1.0),
                                        (L("prefs.pet.preset.large"), 1.60),
                                        (L("prefs.pet.preset.xlarge"), 2.20)
                                    ], id: \.1) { label, value in
                                        let active = abs(model.petScale - value) < 0.03
                                        Button {
                                            model.setPetScale(value)
                                        } label: {
                                            Text(label)
                                                .font(.system(size: 10.5, weight: active ? .semibold : .regular))
                                                .foregroundStyle(active ? accent.primary : Color.quiet)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3.5)
                                                .background(active ? accent.wash : Color.primary.opacity(0.05), in: Capsule())
                                                .overlay(Capsule().strokeBorder(active ? accent.border : .clear, lineWidth: 0.75))
                                                .contentShape(Capsule())
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }

                        rowDivider

                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(L("prefs.pet.idle")).font(.system(size: 13, weight: .medium))
                                    Text(L("prefs.pet.idleSub")).font(.system(size: 11)).foregroundStyle(Color.quiet)
                                }
                                Spacer()
                                Stepper(value: Binding(
                                    get: { model.displayPreferences.petMotion.interval },
                                    set: model.setPetMotionInterval
                                ), in: PetMotionPreferences.intervalRange, step: 5) {
                                    Text(L("prefs.pet.interval", model.displayPreferences.petMotion.interval))
                                        .font(.system(size: 12))
                                        .monospacedDigit()
                                        .foregroundStyle(Color.quiet)
                                }
                                .fixedSize()
                                .disabled(model.displayPreferences.petMotion.activities.isEmpty)
                            }

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 7) {
                                    ForEach(PetActivity.allCases, id: \.self) { activity in
                                        let selected = model.displayPreferences.petMotion.activities.contains(activity)
                                        Button { model.togglePetActivity(activity) } label: {
                                            Label(activity.title, systemImage: selected ? "checkmark.circle.fill" : "circle")
                                                .font(.system(size: 11.5, weight: .medium))
                                                .fixedSize()
                                                .padding(.horizontal, 9)
                                                .padding(.vertical, 5)
                                                .foregroundStyle(selected ? accent.primary : Color.quiet)
                                                .background(selected ? accent.wash : Color.primary.opacity(0.04), in: Capsule())
                                                .overlay(Capsule().strokeBorder(selected ? accent.border : Color.primary.opacity(0.09), lineWidth: 0.75))
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityAddTraits(selected ? .isSelected : [])
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .id(petSection)

                    // 5. Data & Permissions
                    settingsSection(L("prefs.section.data")) {
                        settingsRow(L("prefs.trashPolicy.title"), subtitle: L("prefs.trashPolicy.subtitle")) {
                            Picker("", selection: Binding(
                                get: { model.data.trashAutoEmpty },
                                set: model.setTrashAutoEmpty
                            )) {
                                ForEach(TrashAutoEmptyPolicy.allCases) { policy in
                                    Text(policy.title).tag(policy)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: 216)
                        }

                        rowDivider

                        settingsRow(L("prefs.backup.title"), subtitle: L("prefs.backup.subtitle")) {
                            HStack(spacing: 8) {
                                Button(L("prefs.backup.import")) { transfer(.importFile) }
                                    .controlSize(.small)
                                    .disabled(!model.vaultAvailable)
                                Button(L("prefs.backup.export")) { transfer(.exportFile) }
                                    .controlSize(.small)
                                    .disabled(!model.vaultAvailable)
                            }
                        }

                        rowDivider

                        settingsRow(L("prefs.access.title"), subtitle: model.tapReady ? L("prefs.access.ready") : L("prefs.access.needed")) {
                            Button(L("prefs.access.check"), action: requestAccess)
                                .controlSize(.small)
                        }
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, 14)
                .padding(.bottom, 28)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .tint(accent.buttonFill)
            .onAppear {
                if desktopSettingsRequest != nil { scroll.scrollTo(petSection, anchor: .top) }
            }
            .onChange(of: desktopSettingsRequest) { request in
                if request != nil {
                    withAnimation(.easeInOut(duration: 0.2)) { scroll.scrollTo(petSection, anchor: .top) }
                }
            }
        }
    }

    private var rowDivider: some View {
        Divider().opacity(0.55)
    }

    private func settingsSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.quiet)
                .padding(.leading, 4)
            VStack(alignment: .leading, spacing: 11) {
                content()
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(model.displayPreferences.cardColor, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(model.displayPreferences.edge, lineWidth: 0.75)
                    .allowsHitTesting(false)
            )
        }
    }

    private func settingsRow<Trailing: View>(_ title: String, subtitle: String?, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 2.5) {
                Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(Color.ink)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(Color.quiet)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 10)
            trailing()
        }
    }
}

private struct ThemeTile: View {
    let theme: WorkspaceTheme
    let accent: AccentTheme
    let selected: Bool

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { bounds in
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 2.5) {
                            Circle().fill(Color(red: 1, green: 0.37, blue: 0.34)).frame(width: 4, height: 4)
                            Circle().fill(Color(red: 1, green: 0.74, blue: 0.18)).frame(width: 4, height: 4)
                            Circle().fill(Color(red: 0.15, green: 0.79, blue: 0.25)).frame(width: 4, height: 4)
                        }
                        Capsule().fill(accent.primary.opacity(0.65)).frame(height: 5).padding(.top, 2)
                        Capsule().fill(Color.primary.opacity(0.14)).frame(height: 3.5)
                        Capsule().fill(Color.primary.opacity(0.10)).frame(height: 3.5)
                        Spacer(minLength: 0)
                    }
                    .padding(5)
                    .frame(width: bounds.size.width * 0.34)
                    .background(theme.previewSidebar)

                    Rectangle().fill(Color.primary.opacity(0.08)).frame(width: 0.75)

                    VStack(alignment: .leading, spacing: 4) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(theme.cardColor)
                            .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.5))
                            .frame(height: 11)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(theme.cardColor)
                            .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.5))
                            .frame(height: 11)
                        Spacer(minLength: 0)
                    }
                    .padding(6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(theme.pageColor)
                }
            }
            .frame(height: 50)
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(selected ? accent.primary : Color.primary.opacity(0.12), lineWidth: selected ? 1.8 : 0.75)
            )
            Text(theme.title)
                .font(.system(size: 11, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? accent.primary : Color.quiet)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}

struct WorkspaceBackdrop: View {
    let preferences: DisplayPreferences
    private static let sheep: NSImage? = Bundle.main.url(forResource: "AppIcon", withExtension: "png")
        .flatMap(NSImage.init(contentsOf:))

    var body: some View {
        preferences.pageColor.overlay(alignment: .bottomTrailing) {
            if preferences.theme == .sheep, let picture = Self.sheep {
                GeometryReader { proxy in
                    Image(nsImage: picture)
                        .resizable()
                        .scaledToFit()
                        .frame(width: min(210, proxy.size.width * 0.30, proxy.size.height * 0.44))
                        .padding(min(24, proxy.size.width * 0.035))
                        .opacity(0.16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
