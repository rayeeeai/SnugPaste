import AppKit
import SwiftUI

typealias ViewState<Value> = SwiftUI.State<Value>

enum WorkspaceSection: String, CaseIterable {
    case stack, history, snippets, compositions, trash, settings

    var title: String {
        switch self {
        case .stack: return L("ws.section.stack")
        case .history: return L("ws.section.history")
        case .snippets: return L("ws.section.snippets")
        case .compositions: return L("ws.section.compositions")
        case .trash: return L("ws.section.trash")
        case .settings: return L("ws.section.settings")
        }
    }

    var icon: String {
        switch self {
        case .stack: return "square.stack.3d.up"
        case .history: return "clock.arrow.circlepath"
        case .snippets: return "square.grid.2x2"
        case .compositions: return "rectangle.stack"
        case .trash: return "trash"
        case .settings: return "gearshape"
        }
    }

    var activeIcon: String {
        switch self {
        case .stack: return "square.stack.3d.up.fill"
        case .history: return "clock.arrow.circlepath"
        case .snippets: return "square.grid.2x2.fill"
        case .compositions: return "rectangle.stack.fill"
        case .trash: return "trash.fill"
        case .settings: return "gearshape.fill"
        }
    }

    var subtitle: String {
        switch self {
        case .stack: return L("ws.sub.stack")
        case .history: return L("ws.sub.history")
        case .snippets: return L("ws.sub.snippets")
        case .compositions: return L("ws.sub.compositions")
        case .trash: return L("ws.sub.trash")
        case .settings: return L("ws.sub.settings")
        }
    }

    var supportsQuickLook: Bool {
        self == .stack || self == .history || self == .trash
    }
}

@MainActor
final class WorkspaceNavigation: ObservableObject {
    @Published var section: WorkspaceSection = .stack
    @Published var draft: StackDraft?
    @Published var snippetDraft: Snippet?
    @Published var desktopSettingsRequest: UUID?
}

struct WorkspaceView: View {
    @ObservedObject var model: ClipboardModel
    var requestAccess: () -> Void
    var transfer: (ArchiveAction) -> Void
    @ObservedObject var navigation: WorkspaceNavigation
    @ObservedObject var historyInteraction: HistoryInteraction
    let paste: (Clip) -> Void

    private var section: WorkspaceSection { navigation.section }
    private var accent: AccentTheme { model.displayPreferences.accent }

    @ViewState private var search = ""
    @ViewState private var stackSearch = ""
    @ViewState private var snippetSearch = ""
    @ViewState private var compositionSearch = ""
    @ViewState private var stackDragList = UUID()
    @ViewState private var filter: ClipboardKind?
    @ViewState private var onlySensitive = false
    @ViewState private var onlyPinned = false
    @ViewState private var modeFilter: PasteMode?
    @ViewState private var hoveredID: UUID?
    @FocusState private var searchFocused: Bool
    @ViewState private var editingComposition: Composition?
    @ViewState private var confirmClear: WorkspaceSection?
    @ViewState private var confirmSnippet: Snippet?

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Rectangle()
                .fill(Color.primary.opacity(0.09))
                .frame(width: 0.75)
            VStack(spacing: 0) {
                unifiedToolbar
                Divider().opacity(0.6)

                if !model.vaultAvailable {
                    banner(L("ws.banner.vaultDown"), action: L("common.retry"), symbol: "lock.fill") { model.loadLibrary() }
                        .padding(.horizontal, 22).padding(.top, 12)
                } else if model.clipboardDenied {
                    banner(L("ws.banner.clipOff"), action: L("ws.banner.openSysSettings"), symbol: "clipboard") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension")!)
                    }
                    .padding(.horizontal, 22).padding(.top, 12)
                } else if (section == .stack || section == .compositions) && model.needsAccessibility {
                    banner(model.keyboardStatus.secureInput ? L("ws.banner.secureInput") : L("ws.banner.needAccess"),
                           action: L("ws.banner.checkAccess"), symbol: "keyboard") { requestAccess() }
                        .padding(.horizontal, 22).padding(.top, 12)
                }

                if let message = model.message {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(accent.primary)
                        Text(message).lineLimit(1)
                        Spacer()
                        iconButton("xmark", L("ws.banner.dismissMsg")) { model.message = nil }
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(accent.wash, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(accent.border, lineWidth: 0.75))
                    .padding(.horizontal, 22)
                    .padding(.top, 10)
                }

                Group {
                    switch section {
                    case .stack: stackView
                    case .history: historyView
                    case .snippets: snippetsView
                    case .compositions: compositionsView
                    case .trash: trashView
                    case .settings:
                        WorkspaceSettings(model: model,
                                          desktopSettingsRequest: navigation.desktopSettingsRequest,
                                          requestAccess: requestAccess,
                                          transfer: transfer)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(WorkspaceBackdrop(preferences: model.displayPreferences))
        }
        .ignoresSafeArea(.all, edges: .top)
        .foregroundStyle(Color.ink)
        .environment(\.woolAccent, accent)
        .environment(\.locale, model.displayPreferences.language.locale)
        .id(model.displayPreferences.language)
        .overlay {
            if section.supportsQuickLook, let clip = historyInteraction.preview {
                ZStack {
                    Color.black.opacity(0.18)
                        .ignoresSafeArea()
                        .onTapGesture { historyInteraction.preview = nil }
                    let isLarge = clip.displayKind == .link || clip.displayKind == .image || clip.displayKind == .file
                    HistoryPreview(model: model, clip: clip, close: { historyInteraction.preview = nil }, paste: paste)
                        .id(clip.id)
                        .frame(maxWidth: isLarge ? 780 : 560, maxHeight: isLarge ? 560 : 440)
                        .padding(24)
                }
                .transition(.opacity)
            }
        }
        .onChange(of: section) { _ in historyInteraction.resetSelection() }
        .onChange(of: search) { _ in historyInteraction.resetSelection() }
        .onChange(of: stackSearch) { _ in historyInteraction.resetSelection() }
        .onChange(of: filter) { _ in historyInteraction.resetSelection() }
        .onChange(of: onlySensitive) { _ in historyInteraction.resetSelection() }
        .onChange(of: onlyPinned) { _ in historyInteraction.resetSelection() }
        .onChange(of: modeFilter) { _ in historyInteraction.resetSelection() }
        .onChange(of: historyInteraction.navigationTick) { _ in hoveredID = nil }
        .sheet(item: $navigation.draft) { draft in
            StackEditor(draft: draft, save: model.saveDraft)
                .environment(\.woolAccent, accent)
                .environment(\.locale, model.displayPreferences.language.locale)
        }
        .sheet(item: $navigation.snippetDraft) { snippet in
            SnippetEditor(draft: snippet,
                          isNew: !model.data.snippets.contains { $0.id == snippet.id },
                          save: model.saveSnippet)
                .environment(\.woolAccent, accent)
                .environment(\.locale, model.displayPreferences.language.locale)
        }
        .sheet(item: $editingComposition) { composition in
            CompositionEditor(draft: composition,
                              isNew: !model.data.compositions.contains { $0.id == composition.id },
                              snippets: model.data.snippets,
                              save: model.saveComposition)
                .environment(\.woolAccent, accent)
                .environment(\.locale, model.displayPreferences.language.locale)
        }
        .confirmationDialog(clearTitle, isPresented: Binding(
            get: { confirmClear != nil }, set: { if !$0 { confirmClear = nil } }
        ), titleVisibility: .visible, presenting: confirmClear) { target in
            switch target {
            case .stack:
                Button(L("ws.dialog.clearStack.btn"), role: .destructive) { model.clearStack() }
                Button(L("common.cancel"), role: .cancel) {}
            case .trash:
                Button(L("ws.dialog.emptyTrash.keep")) { model.emptyTrash(deleteFromHistory: false) }
                Button(L("ws.dialog.emptyTrash.all"), role: .destructive) { model.emptyTrash(deleteFromHistory: true) }
                Button(L("common.cancel"), role: .cancel) {}
            default:
                Button(L("ws.dialog.clearHistory.btn"), role: .destructive) { model.clearHistory() }
                Button(L("common.cancel"), role: .cancel) {}
            }
        } message: { target in
            switch target {
            case .stack: Text(L("ws.dialog.clearStack.msg"))
            case .trash: Text(L("ws.dialog.emptyTrash.msg"))
            default: Text(L("ws.dialog.clearHistory.msg"))
            }
        }
        .confirmationDialog(L("ws.dialog.deleteSnippet.title"), isPresented: Binding(
            get: { confirmSnippet != nil }, set: { if !$0 { confirmSnippet = nil } }
        ), titleVisibility: .visible, presenting: confirmSnippet) { snippet in
            Button(L("ws.dialog.deleteSnippet.btn"), role: .destructive) { model.deleteSnippet(snippet.id) }
            Button(L("common.cancel"), role: .cancel) {}
        } message: { snippet in
            Text(L("ws.dialog.deleteSnippet.msg", snippet.name))
        }
    }

    private var clearTitle: String {
        switch confirmClear {
        case .stack: return L("ws.dialog.clearStack.title")
        case .trash: return L("ws.dialog.emptyTrash.title")
        default: return L("ws.dialog.clearHistory.title")
        }
    }

    // MARK: - Native Frosted Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Brand header neatly cleared below traffic lights
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(accent.wash)
                        .frame(width: 32, height: 32)
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(accent.border.opacity(0.65), lineWidth: 0.75)
                        )
                    Image(nsImage: MenuArtwork.emblem(model.data.mode))
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 21)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(L("app.name")).font(.system(size: 15, weight: .semibold))
                    Text(L("app.brand.sub")).font(.system(size: 10, weight: .medium)).foregroundStyle(Color.quiet)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.top, 38)
            .padding(.bottom, 16)
            .background(WindowDragArea())

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    sidebarGroup(L("ws.sidebar.clipboard"), items: [.stack, .history])
                    sidebarGroup(L("ws.sidebar.reuse"), items: [.snippets, .compositions, .trash])
                }
                .padding(.horizontal, 10)
            }

            Spacer(minLength: 8)

            VStack(spacing: 6) {
                sidebarItem(.settings)
                    .padding(.horizontal, 10)
                Divider().opacity(0.45).padding(.horizontal, 12)
                HStack(spacing: 7) {
                    let active = model.vaultAvailable && !model.clipboardDenied
                    Circle()
                        .fill(active ? Color(nsColor: .systemGreen) : Color(nsColor: .systemOrange))
                        .frame(width: 6.5, height: 6.5)
                    Text(model.preview ? L("ws.sidebar.previewMode") : active ? L("ws.sidebar.encrypted") : L("ws.sidebar.restricted"))
                        .font(.system(size: 11))
                        .foregroundStyle(Color.quiet)
                        .lineLimit(1)
                    Spacer()
                    Menu {
                        Button(L("prefs.backup.import")) { transfer(.importFile) }
                        Button(L("prefs.backup.export")) { transfer(.exportFile) }
                    } label: {
                        Image(systemName: "tray.and.arrow.down")
                            .font(.system(size: 12))
                            .foregroundStyle(Color.quiet)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .disabled(!model.vaultAvailable)
                    .help(L("ws.sidebar.transferHelp"))
                }
                .padding(.horizontal, 14)
                .padding(.top, 4)
                .padding(.bottom, 13)
            }
        }
        .frame(width: 204)
        .frame(maxHeight: .infinity)
        .background(FrostedSurface(material: .sidebar, tint: model.displayPreferences.theme.sidebarTint))
    }

    private func sidebarGroup(_ heading: String, items: [WorkspaceSection]) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(heading)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(Color.subtle)
                .padding(.horizontal, 10)
                .padding(.bottom, 2)
            ForEach(items, id: \.self) { item in
                sidebarItem(item)
            }
        }
    }

    private func sidebarItem(_ item: WorkspaceSection) -> some View {
        let selected = section == item
        return Button {
            navigation.desktopSettingsRequest = nil
            navigation.section = item
        } label: {
            HStack(spacing: 9) {
                Image(systemName: selected ? item.activeIcon : item.icon)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(selected ? accent.primary : Color.quiet)
                    .frame(width: 18)
                Text(item.title)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color.ink : Color.ink.opacity(0.84))
                    .lineLimit(1)
                Spacer(minLength: 2)
                sidebarBadge(for: item, selected: selected)
            }
            .padding(.horizontal, 10)
            .frame(height: 31)
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .background(
                selected ? Color.primary.opacity(0.085) : Color.clear,
                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private func sidebarBadge(for item: WorkspaceSection, selected: Bool) -> some View {
        if item == .stack && !model.data.stack.isEmpty {
            Text("\(model.data.stack.count)")
                .font(.system(size: 10.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(selected ? .white : accent.primary)
                .padding(.horizontal, 6)
                .padding(.vertical, 1.5)
                .background(selected ? accent.buttonFill : accent.wash, in: Capsule())
        } else if item == .trash && model.trashIsFull {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 12))
                .foregroundStyle(.orange)
        } else if item == .trash && !model.data.trash.isEmpty {
            Text("\(model.data.trash.count)")
                .font(.system(size: 10.5, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(Color.quiet)
        }
    }

    // MARK: - Unified macOS Toolbar

    private var unifiedToolbar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 7) {
                    Text(section.title)
                        .font(.system(size: 16, weight: .semibold))
                        .lineLimit(1)
                        .accessibilityAddTraits(.isHeader)
                    if let badge = toolbarCountBadge {
                        Text(badge)
                            .font(.system(size: 11, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(Color.quiet)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 1.5)
                            .background(Color.primary.opacity(0.06), in: Capsule())
                    }
                }
                Text(section == .stack && model.data.mode == .classic
                     ? L("ws.stack.pausedBanner")
                     : section.subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.quiet)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            ModeSelector(selection: model.data.mode, select: { model.setMode($0) })
                .disabled(!model.vaultAvailable)

            if section == .stack {
                primaryButton(L("ws.btn.new"), icon: "plus") { navigation.draft = model.draft(for: nil) }
                    .disabled(!model.vaultAvailable)
            } else if section == .snippets {
                primaryButton(L("ws.btn.newSnippet"), icon: "plus") { navigation.snippetDraft = Snippet() }
                    .disabled(!model.vaultAvailable)
            } else if section == .compositions, !model.data.snippets.isEmpty {
                primaryButton(L("ws.btn.newCombo"), icon: "plus") { editingComposition = Composition() }
                    .disabled(!model.vaultAvailable)
            } else if section == .trash, !model.data.trash.isEmpty {
                Button(L("ws.btn.emptyTrash")) { confirmClear = .trash }
                    .controlSize(.regular)
            }
        }
        .padding(.horizontal, 22)
        .frame(height: 58)
        .background(WindowDragArea())
    }

    private var toolbarCountBadge: String? {
        switch section {
        case .stack: return model.data.stack.isEmpty ? nil : L("ws.badge.stack", model.data.stack.count)
        case .history: return model.history.isEmpty ? nil : L("ws.badge.history", model.history.count)
        case .snippets: return model.data.snippets.isEmpty ? nil : L("ws.badge.snippets", model.data.snippets.count)
        case .compositions: return model.data.compositions.isEmpty ? nil : L("ws.badge.combos", model.data.compositions.count)
        case .trash: return model.data.trash.isEmpty ? nil : L("ws.badge.trash", model.data.trash.count)
        case .settings: return nil
        }
    }

    // MARK: - Stack View

    private var stackView: some View {
        let stack = model.stack
        let matches = stack.filter { $0.matches(stackSearch.trimmed) }
        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                searchField(L("ws.stack.search"), text: $stackSearch)

                // 1-click LIFO <-> FIFO order switcher
                Button { model.toggleStackOrder() } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(model.data.stackOrder.shortTitle)
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundStyle(accent.primary)
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background(accent.wash, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(accent.border, lineWidth: 0.75))
                }
                .buttonStyle(.plain)
                .help(L("popover.orderHelp"))

                // Split Rule Dropdown Pill (Off / Line / Paragraph / Sentence / Tab / Custom)
                Menu {
                    Button { model.setSplitRule(.off) } label: {
                        Label(L("ws.stack.splitOffMenu"), systemImage: model.data.splitRule == .off ? "checkmark" : "rectangle")
                    }
                    Divider()
                    ForEach(SplitRule.activeCases) { rule in
                        let summary = SplitRule.summaryDelimiters(model.data.customSplitDelimiters)
                        let label = rule == .custom && !summary.isEmpty
                            ? "\(rule.title) (\(summary))"
                            : rule.title
                        Button { model.setSplitRule(rule) } label: {
                            Label(label, systemImage: model.data.splitRule == rule ? "checkmark" : rule.icon)
                        }
                    }
                    Divider()
                    Button {
                        model.setSplitRule(.custom)
                        navigation.section = .settings
                    } label: {
                        Label(L("popover.splitCustomMenu"), systemImage: "slider.horizontal.3")
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: model.data.splitRule.icon)
                            .font(.system(size: 10.5))
                        Text(model.data.splitRule.pillTitle(customDelimiters: model.data.customSplitDelimiters))
                            .font(.system(size: 11.5, weight: .medium))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5, weight: .semibold))
                            .opacity(0.65)
                    }
                    .foregroundStyle(model.data.splitRule != .off ? accent.primary : Color.quiet)
                    .padding(.horizontal, 9)
                    .frame(height: 30)
                    .background(model.data.splitRule != .off ? accent.wash : model.displayPreferences.cardColor,
                                in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(model.data.splitRule != .off ? accent.border : model.displayPreferences.edge, lineWidth: 0.75))
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help(model.data.splitRule.detail)

                if model.needsAccessibility && !stack.isEmpty {
                    Button { _ = model.stageTopForStandardPaste() } label: {
                        Text(L("popover.stageManual"))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Color.ink)
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(model.displayPreferences.cardColor, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(model.displayPreferences.edge, lineWidth: 0.75))
                    }
                    .buttonStyle(.plain)
                }
                if !stack.isEmpty {
                    Button { confirmClear = .stack } label: {
                        Text(L("common.clear"))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Color.quiet)
                            .padding(.horizontal, 9)
                            .frame(height: 30)
                    }
                    .buttonStyle(ClipboardActionStyle(cornerRadius: 7))
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)

            if historyInteraction.selectedIDs.count > 1 {
                multiSelectBar(scope: .stack)
                    .padding(.horizontal, 22)
                    .padding(.bottom, 8)
            }

            if matches.isEmpty {
                empty(stack.isEmpty ? L("popover.empty.stackEmpty") : L("ws.stack.emptyNoMatch"),
                      detail: stack.isEmpty
                        ? L("ws.stack.emptyDetail")
                        : L("ws.empty.tryKeyword"),
                      icon: "square.stack.3d.up")
            } else {
                HistoryViewport(interaction: historyInteraction, items: matches.map(\.id), deleteScope: .stack) {
                    LazyVStack(spacing: 6) {
                        ForEach(Array(matches.enumerated()), id: \.element.id) { index, clip in
                            let isNext = clip.id == stack.first?.id && model.data.mode == .stack
                            let isSelected = historyInteraction.isSelected(clip.id)
                            clipCard(clip,
                                     orderNumber: index + 1,
                                     next: isNext,
                                     selected: isSelected,
                                     hovered: hoveredID == clip.id,
                                     showModeTag: false) {
                                if let number = historyInteraction.number(for: clip.id) {
                                    ShortcutBadge(number: number)
                                }
                                if model.data.uses(for: clip.id) > 1 {
                                    HStack(spacing: 2) {
                                        if hoveredID == clip.id || isSelected {
                                            Button { model.adjustUses(for: clip.id, delta: -1) } label: {
                                                Image(systemName: "minus").font(.system(size: 9, weight: .bold))
                                                    .foregroundStyle(accent.primary)
                                                    .frame(width: 16, height: 16)
                                                    .background(accent.wash, in: Circle())
                                            }.buttonStyle(.plain).help(L("action.usesMinus"))
                                        }
                                        Button { navigation.draft = model.draft(for: clip) } label: {
                                            PasteUsesLabel(count: model.data.uses(for: clip.id))
                                        }.buttonStyle(.plain)
                                        if hoveredID == clip.id || isSelected {
                                            Button { model.adjustUses(for: clip.id, delta: 1) } label: {
                                                Image(systemName: "plus").font(.system(size: 9, weight: .bold))
                                                    .foregroundStyle(accent.primary)
                                                    .frame(width: 16, height: 16)
                                                    .background(accent.wash, in: Circle())
                                            }.buttonStyle(.plain).help(L("action.usesPlus"))
                                        }
                                    }
                                } else if isNext {
                                    Text(L("popover.nextBadge"))
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(accent.primary)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2.5)
                                        .background(accent.wash, in: Capsule())
                                }
                                if hoveredID == clip.id || isSelected {
                                    iconButton("doc.on.doc", L("action.copyToClipboard")) { model.copyClip(clip) }
                                    iconButton("eye", clip.displayKind == .link ? L("action.previewWeb") : L("action.quickLook")) {
                                        searchFocused = false
                                        historyInteraction.select(clip)
                                        historyInteraction.preview = clip
                                    }
                                    iconButton("pencil", L("action.editItemShort")) { navigation.draft = model.draft(for: clip) }
                                    iconButton("minus.circle", L("action.removeFromStack")) { model.removeFromStack(clip.id) }
                                }
                                ReorderHandle(payload: RowReorder(list: stackDragList, item: clip.id), label: clip.title)
                            }
                            .historyRowFrame(clip.id, in: historyInteraction)
                            .modifier(ReorderDestination(list: stackDragList, target: clip.id) { dragged, target in
                                let visible = model.stack.filter { $0.matches(stackSearch.trimmed) }.map(\.id)
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    model.reorderStack(RowReorder.move(dragged, onto: target, in: visible))
                                }
                            })
                            .onHover { inside in
                                if inside { hoveredID = clip.id }
                                else if hoveredID == clip.id { hoveredID = nil }
                            }
                            .id(clip.id)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 16)
                }
            }

            footer(left: L("ws.stack.footerLeft", matches.count, model.data.stackOrder.title),
                   keycap: "⌘ V",
                   right: model.data.mode == .stack
                       ? (model.data.autoReturnToClassicWhenEmpty ? L("ws.stack.footerAutoReturn") : L("ws.stack.footerNormal"))
                       : L("ws.stack.footerPaused"))
        }
    }

    // MARK: - History View

    private var filteredHistory: [Clip] {
        model.history.filter { clip in
            (!onlyPinned || clip.isPinned)
                && (!onlySensitive || clip.displayKind.isSensitive)
                && (filter == nil || clip.displayKind == filter)
                && (modeFilter == nil || clip.copiedInMode == modeFilter)
                && clip.matches(search.trimmed)
        }
    }

    private var historyView: some View {
        let matches = filteredHistory
        return VStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    searchField(L("ws.history.search"), text: $search)

                    // Mode origin filter (Unified history with optional mode filter)
                    Menu {
                        Button { modeFilter = nil } label: { Label(L("ws.history.sourceAll"), systemImage: modeFilter == nil ? "checkmark" : "circle.grid.2x2") }
                        Divider()
                        Button { modeFilter = .stack } label: { Label(L("ws.history.sourceStack"), systemImage: modeFilter == .stack ? "checkmark" : "square.stack.3d.up") }
                        Button { modeFilter = .classic } label: { Label(L("ws.history.sourceClassic"), systemImage: modeFilter == .classic ? "checkmark" : "doc.on.clipboard") }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "line.3.horizontal.decrease.circle")
                                .font(.system(size: 11.5))
                            Text(modeFilter == nil ? L("ws.history.sourceAllShort") : modeFilter == .stack ? L("mode.stack") : L("mode.classic"))
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundStyle(modeFilter == nil ? Color.quiet : accent.primary)
                        .padding(.horizontal, 9)
                        .frame(height: 30)
                        .background(modeFilter == nil ? model.displayPreferences.cardColor : accent.wash,
                                    in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(modeFilter == nil ? model.displayPreferences.edge : accent.border, lineWidth: 0.75))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()

                    if !model.data.history.isEmpty {
                        Menu {
                            Button(L("ws.history.clearMenu"), role: .destructive) { confirmClear = .history }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .font(.system(size: 15))
                                .foregroundStyle(Color.quiet)
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize()
                        .accessibilityLabel(L("ws.history.menuA11y"))
                    }
                }

                // Clean horizontal category filter pills
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        filterChip(L("filter.all"), icon: nil, active: filter == nil && !onlyPinned && !onlySensitive) {
                            filter = nil
                            onlyPinned = false
                            onlySensitive = false
                        }
                        filterChip(L("filter.pinned"), icon: "star.fill", active: onlyPinned, tint: .orange) {
                            onlyPinned.toggle()
                        }
                        ForEach([ClipboardKind.text, .link, .code, .image, .file, .email, .color], id: \.self) { kind in
                            filterChip(kind.title, icon: kind.icon, active: filter == kind) {
                                onlySensitive = false
                                filter = filter == kind ? nil : kind
                            }
                        }
                        filterChip(L("ws.history.filterSensitive"), icon: "lock.shield", active: onlySensitive, tint: Color(nsColor: .systemOrange)) {
                            filter = nil
                            onlySensitive.toggle()
                        }
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)

            if historyInteraction.selectedIDs.count > 1 {
                multiSelectBar(scope: .history)
                    .padding(.horizontal, 22)
                    .padding(.bottom, 8)
            }

            if matches.isEmpty {
                empty(model.history.isEmpty ? L("ws.history.emptyTitle") : L("ws.history.emptyNoMatch"),
                      detail: model.history.isEmpty ? L("ws.history.emptyDetail") : L("ws.history.emptyFilterDetail"),
                      icon: model.history.isEmpty ? "clock.arrow.circlepath" : "magnifyingglass")
            } else {
                HistoryViewport(interaction: historyInteraction, items: matches.map(\.id), deleteScope: .history) {
                    LazyVStack(spacing: 6) {
                        ForEach(matches) { clip in
                            let isHovered = hoveredID == clip.id
                            let isSelected = historyInteraction.isSelected(clip.id)
                            clipCard(clip,
                                     orderNumber: nil,
                                     next: false,
                                     selected: isSelected,
                                     hovered: isHovered,
                                     showModeTag: true) {
                                if let number = historyInteraction.number(for: clip.id) {
                                    ShortcutBadge(number: number)
                                } else if clip.totalCopies > 1 && !(isHovered || isSelected) {
                                    CopyCountBadge(count: clip.totalCopies)
                                }
                                if isHovered || isSelected {
                                    iconButton(clip.isPinned ? "star.fill" : "star",
                                               clip.isPinned ? L("action.unpin") : L("action.pin"),
                                               tint: clip.isPinned ? .orange : Color.quiet) {
                                        model.togglePin(clip.id)
                                    }
                                    iconButton("eye", clip.displayKind == .link ? L("action.previewWeb") : L("action.quickLook")) {
                                        searchFocused = false
                                        historyInteraction.select(clip)
                                        historyInteraction.preview = clip
                                    }
                                    iconButton("square.stack.3d.up", L("ql.btn.queueTop")) { model.queueClip(clip) }
                                    iconButton("arrow.down.to.line", L("action.pasteToCursorKey")) { paste(clip) }
                                }
                                rowMenu(accessibility: L("ws.history.rowMenuA11y")) {
                                    Button(clip.displayKind == .link ? L("action.previewWeb") : L("action.fullPreview")) {
                                        searchFocused = false
                                        historyInteraction.select(clip)
                                        historyInteraction.preview = clip
                                    }
                                    Button(L("action.pasteToCursor")) { paste(clip) }
                                    Divider()
                                    Button(L("common.copy")) { model.copyClip(clip) }
                                    if [.text, .code, .other].contains(clip.displayKind) {
                                        Button(L("action.copyPlainText")) { model.copyPlainText(clip) }
                                        Button(L("action.mergeLines")) { model.copyMergedLines(clip) }
                                    }
                                    Button(L("ql.btn.queueTop")) { model.queueClip(clip) }
                                    let splitOptions = model.availableSplitRules(for: clip)
                                    if !splitOptions.isEmpty {
                                        Menu(L("action.splitIntoStack")) {
                                            ForEach(splitOptions, id: \.rule) { option in
                                                let summary = SplitRule.summaryDelimiters(model.data.customSplitDelimiters)
                                                let title = option.rule == .custom && !summary.isEmpty
                                                    ? L("action.splitCustomOption", summary, option.count)
                                                    : L("action.splitRuleOption", option.rule.title, option.count)
                                                Button { model.splitClipIntoStack(clip, rule: option.rule) } label: {
                                                    Label(title, systemImage: option.rule.icon)
                                                }
                                            }
                                        }
                                    }
                                    Divider()
                                    Button(clip.isPinned ? L("action.unpin") : L("action.pin")) { model.togglePin(clip.id) }
                                    Button(L("action.saveAsSnippet")) { navigation.snippetDraft = model.snippetDraft(from: clip) }
                                    if let address = model.displayAddress(for: clip) {
                                        Button(address.isFileURL ? L("ql.revealInFinder") : L("ql.openInBrowser")) { model.openAddress(address) }
                                    }
                                    Divider()
                                    Button(L("action.moveToTrash"), role: .destructive) { model.deleteClip(clip.id) }
                                }
                            }
                            .historyRowFrame(clip.id, in: historyInteraction)
                            .onHover { inside in
                                if inside { hoveredID = clip.id }
                                else if hoveredID == clip.id { hoveredID = nil }
                            }
                            .id(clip.id)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 16)
                }
            }

            footer(left: L("ws.history.footerLeft", matches.count),
                   keycap: "⇧ / ⌫ / ⌘Z",
                   right: L("ws.history.footerRight"))
        }
    }

    private func filterChip(_ title: String, icon: String?, active: Bool, tint: Color? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(active ? (tint ?? accent.primary) : (tint ?? Color.quiet))
                }
                Text(title)
                    .font(.system(size: 11.5, weight: active ? .semibold : .regular))
            }
            .foregroundStyle(active ? accent.primary : Color.quiet)
            .padding(.horizontal, 9)
            .frame(height: 24)
            .background(active ? accent.wash : Color.primary.opacity(0.045), in: Capsule())
            .overlay(Capsule().strokeBorder(active ? accent.border : .clear, lineWidth: 0.75))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Snippets View

    private var snippetsView: some View {
        let keyword = snippetSearch.trimmed
        let items = model.data.snippets.filter {
            keyword.isEmpty || $0.name.localizedCaseInsensitiveContains(keyword) || $0.kind.title.localizedCaseInsensitiveContains(keyword)
        }
        return VStack(spacing: 0) {
            if !model.data.snippets.isEmpty {
                searchField(L("ws.snippets.search"), text: $snippetSearch)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
            }
            if items.isEmpty {
                empty(model.data.snippets.isEmpty ? L("ws.snippets.emptyTitle") : L("ws.snippets.emptyNoMatch"),
                      detail: model.data.snippets.isEmpty
                        ? L("ws.snippets.emptyDetail")
                        : L("ws.empty.tryKeyword"),
                      icon: "square.grid.2x2")
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(items) { item in
                            card(icon: item.kind.icon, iconTint: item.kind.badgeTint,
                                 title: item.name, detail: "\(item.kind.title)  ·  \(item.preview)") {
                                Button(L("common.copy")) { model.copySnippet(item) }
                                    .controlSize(.small)
                                rowMenu(accessibility: L("ws.snippets.menuA11y")) {
                                    Button(L("ws.snippets.edit")) { navigation.snippetDraft = item }
                                    Button(L("ws.snippets.delete"), role: .destructive) { confirmSnippet = item }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 16)
                }
            }
            footer(left: L("ws.snippets.footerLeft", model.data.snippets.count), keycap: nil, right: L("ws.snippets.footerRight"))
        }
    }

    // MARK: - Compositions View

    private var compositionsView: some View {
        let keyword = compositionSearch.trimmed
        let items = model.data.compositions.filter {
            keyword.isEmpty || $0.name.localizedCaseInsensitiveContains(keyword)
        }
        return VStack(spacing: 0) {
            if !model.data.compositions.isEmpty {
                searchField(L("popover.searchCombos"), text: $compositionSearch)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
            }
            if items.isEmpty {
                empty(model.data.compositions.isEmpty ? L("popover.combos.empty") : L("popover.combos.noMatch"),
                      detail: model.data.snippets.isEmpty
                        ? L("ws.combos.emptyDetailNone")
                        : L("ws.combos.emptyDetailSome"),
                      icon: "rectangle.stack")
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(items) { item in
                            let parts = model.resolved(item)
                            let ready = (1...Composition.limit).contains(parts.count)
                            card(icon: "rectangle.stack.fill", iconTint: accent.primary,
                                 title: item.name,
                                 detail: parts.isEmpty ? L("ws.combos.editHint") : parts.map(\.name).joined(separator: "  →  ")) {
                                Button(model.data.mode == .stack ? L("popover.combos.queueBtn") : L("ws.combos.switchAndQueue")) { model.copyComposition(item) }
                                    .buttonStyle(.borderedProminent)
                                    .tint(accent.buttonFill)
                                    .controlSize(.small)
                                    .disabled(!ready)
                                    .help(model.data.mode == .stack ? L("ws.combos.queueHelpStack") : L("ws.combos.queueHelpClassic"))
                                rowMenu(accessibility: L("ws.combos.menuA11y")) {
                                    Button(L("ws.combos.edit")) { editingComposition = item }
                                    Divider()
                                    Button(L("ws.combos.delete"), role: .destructive) { model.deleteComposition(item.id) }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 16)
                }
            }
            footer(left: L("popover.footer.combos", model.data.compositions.count), keycap: nil, right: L("ws.combos.footerRight", Composition.limit))
        }
    }

    // MARK: - Trash View

    private var trashView: some View {
        VStack(spacing: 0) {
            // Trash policy strip & Undo quick button
            HStack(spacing: 8) {
                Menu {
                    ForEach(TrashAutoEmptyPolicy.allCases) { policy in
                        Button { model.setTrashAutoEmpty(policy) } label: {
                            Label(policy.title, systemImage: model.data.trashAutoEmpty == policy ? "checkmark" : "clock")
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 10.5))
                        Text(L("ws.trash.autoEmptyPrefix", model.data.trashAutoEmpty.shortTitle))
                            .font(.system(size: 11.5, weight: .medium))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5, weight: .semibold))
                            .opacity(0.65)
                    }
                    .foregroundStyle(model.data.trashAutoEmpty == .never ? Color.quiet : accent.primary)
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .background(model.data.trashAutoEmpty == .never ? model.displayPreferences.cardColor : accent.wash,
                                in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(model.data.trashAutoEmpty == .never ? model.displayPreferences.edge : accent.border, lineWidth: 0.75))
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help(L("ws.trash.autoEmptyHelp"))

                Spacer()

                if model.canUndo {
                    Button { _ = model.undoLastAction() } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text(L("ws.trash.undoBtn"))
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundStyle(accent.primary)
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .background(accent.wash, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(accent.border, lineWidth: 0.75))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 6)

            if model.trashIsFull {
                banner(L("ws.trash.fullBanner"), action: L("ws.trash.emptyBtnShort"), symbol: "exclamationmark.circle.fill") {
                    confirmClear = .trash
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 6)
            }

            if historyInteraction.selectedIDs.count > 1 {
                multiSelectBar(scope: .trash)
                    .padding(.horizontal, 22)
                    .padding(.bottom, 8)
            }

            if model.data.trash.isEmpty {
                empty(L("ws.trash.emptyTitle"), detail: L("ws.trash.emptyDetail"), icon: "trash")
            } else {
                HistoryViewport(interaction: historyInteraction, items: model.trash.map(\.clip.id), deleteScope: .trash) {
                    LazyVStack(spacing: 6) {
                        ForEach(model.trash, id: \.note.id) { entry in
                            let clip = entry.clip
                            let isSelected = historyInteraction.isSelected(clip.id)
                            let isDeleted = entry.note.reason == .deleted
                            clipCard(clip,
                                     orderNumber: nil,
                                     next: false,
                                     selected: isSelected,
                                     hovered: hoveredID == clip.id,
                                     showModeTag: false) {
                                Text(entry.note.reason.title)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(isDeleted ? Color(nsColor: .systemRed) : accent.primary)
                                    .padding(.horizontal, 6.5)
                                    .padding(.vertical, 2.5)
                                    .background((isDeleted ? Color(nsColor: .systemRed).opacity(0.10) : accent.wash), in: Capsule())

                                iconButton("eye", L("action.quickLook")) {
                                    historyInteraction.select(clip)
                                    historyInteraction.preview = clip
                                }
                                Button(isDeleted ? L("ws.trash.restoreHistory") : L("ws.trash.restoreTop")) {
                                    model.restoreFromTrash(entry.note.id)
                                }
                                .controlSize(.small)
                                iconButton("trash", L("action.deleteForever")) {
                                    _ = model.permanentlyDeleteFromTrash([entry.note.id])
                                }
                            }
                            .historyRowFrame(clip.id, in: historyInteraction)
                            .onHover { inside in
                                if inside { hoveredID = clip.id }
                                else if hoveredID == clip.id { hoveredID = nil }
                            }
                            .id(clip.id)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 6)
                    .padding(.bottom, 16)
                }
            }
            footer(left: L("ws.trash.footerLeft", model.data.trash.count, ByteCountFormatter.string(fromByteCount: Int64(model.trashBytes), countStyle: .file)),
                   keycap: "⌫ / ⌘Z",
                   right: L("ws.trash.autoEmptyPrefix", model.data.trashAutoEmpty.shortTitle))
        }
    }

    private func multiSelectBar(scope: DeleteScope) -> some View {
        let ids = historyInteraction.orderedSelectedIDs()
        return HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 12.5))
                .foregroundStyle(accent.primary)
            Text(L("ws.batch.selected", ids.count))
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
            Spacer()
            if scope == .history {
                Button(L("ql.btn.queueTop")) {
                    model.queueClips(ids)
                    historyInteraction.resetSelection()
                }
                .controlSize(.small)
            } else if scope == .trash {
                Button(L("ws.batch.restore")) {
                    model.restoreMultipleFromTrash(ids)
                    historyInteraction.resetSelection()
                }
                .controlSize(.small)
            }
            Button(role: .destructive) {
                switch scope {
                case .stack: _ = model.softDeleteClips(ids, fromStackOnly: true)
                case .history: _ = model.softDeleteClips(ids, fromStackOnly: false)
                case .trash: _ = model.permanentlyDeleteFromTrash(ids)
                case .none: break
                }
                historyInteraction.resetSelection()
            } label: {
                Label(scope == .trash ? L("ws.batch.deleteForever") : L("ws.batch.moveToTrash"), systemImage: "trash")
            }
            .controlSize(.small)
            Button(L("ws.batch.deselect")) { historyInteraction.resetSelection() }
                .buttonStyle(.plain)
                .font(.system(size: 11.5))
                .foregroundStyle(Color.quiet)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(accent.wash, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(accent.border, lineWidth: 0.75))
    }

    // MARK: - Shared Apple-Native Cards & Controls

    private func searchField(_ placeholder: String, text: Binding<String>) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12))
                .foregroundStyle(Color.quiet)
            TextField(placeholder, text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .focused($searchFocused)
            if !text.wrappedValue.isEmpty {
                Button { text.wrappedValue = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.quiet)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("common.clearSearch"))
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background(model.displayPreferences.cardColor, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(model.displayPreferences.edge, lineWidth: 0.75))
    }

    private func clipCard<Trailing: View>(_ clip: Clip,
                                          orderNumber: Int?,
                                          next: Bool,
                                          selected: Bool,
                                          hovered: Bool,
                                          showModeTag: Bool,
                                          @ViewBuilder actions: () -> Trailing) -> some View {
        let primaryText = (clip.displayKind == .link ? clip.pageTitle : nil) ?? clip.title
        return HStack(spacing: 11) {
            HStack(spacing: 11) {
                if historyInteraction.selectedIDs.count > 1 {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(selected ? accent.primary : Color.subtle.opacity(0.65))
                }
                if let orderNumber {
                    Text("\(orderNumber)")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(next ? .white : Color.quiet)
                        .frame(width: 22, height: 22)
                        .background(next ? accent.buttonFill : Color.primary.opacity(0.075), in: Circle())
                }
                ClipSourceBadge(icon: model.appIcon(for: clip), clip: clip, size: 34)
                if clip.displayKind == .image {
                    ClipPreview(model: model, clip: clip, width: 66, height: 44)
                }
                VStack(alignment: .leading, spacing: 3.5) {
                    HStack(spacing: 5) {
                        if clip.isPinned {
                            Image(systemName: "star.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(.orange)
                        }
                        Text(primaryText)
                            .font(clip.displayKind == .code
                                  ? .system(size: 12.5, weight: .medium, design: .monospaced)
                                  : .system(size: 13.5, weight: .medium))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    HStack(spacing: 5) {
                        Text(clip.displayKind.title)
                            .foregroundStyle(clip.displayKind.badgeTint)
                            .fontWeight(.medium)
                        Text("·")
                        Text(clip.source).lineLimit(1)
                        if showModeTag, let mode = clip.copiedInMode {
                            Text("· \(mode.title)")
                        }
                        if let address = model.displayAddress(for: clip) {
                            Text("· \(ClipboardPayload.displayAddress(address))")
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                    .font(.system(size: 11))
                    .foregroundStyle(Color.quiet)
                }
                Spacer(minLength: 6)
                Text(clip.date, format: Calendar.current.isDateInToday(clip.date) ? .dateTime.hour().minute() : .dateTime.month().day())
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(Color.subtle)
            }
            .frame(minHeight: 42)
            .contentShape(Rectangle())
            .onTapGesture {
                let modifiers = NSEvent.modifierFlags
                searchFocused = false
                NSApp.keyWindow?.makeFirstResponder(nil)
                if historyInteraction.handleTap(on: clip, modifiers: modifiers, resolve: { model.record($0) }) {
                    if section == .history { paste(clip) }
                    else if section == .stack { model.copyClip(clip) }
                }
            }

            actions()
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 8)
        .frame(minHeight: 58)
        .background(
            selected ? accent.wash
            : hovered ? model.displayPreferences.cardColor
            : model.displayPreferences.cardColor.opacity(0.92),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(selected ? accent.primary.opacity(0.65) : model.displayPreferences.edge,
                              lineWidth: selected ? 1.25 : 0.75)
                .allowsHitTesting(false)
        )
        .contextMenu {
            Button(clip.displayKind == .link ? L("action.previewWeb") : L("action.quickLook")) {
                historyInteraction.select(clip)
                historyInteraction.preview = clip
            }
            Button(L("action.pasteToCursor")) { paste(clip) }
            Divider()
            Button(L("common.copy")) { model.copyClip(clip) }
            if [.text, .code, .other].contains(clip.displayKind) {
                Button(L("action.copyPlainText")) { model.copyPlainText(clip) }
                Button(L("action.mergeLines")) { model.copyMergedLines(clip) }
            }
            if !model.data.stack.contains(clip.id) {
                Button(L("ql.btn.queueTop")) { model.queueClip(clip) }
            }
            let splitOptions = model.availableSplitRules(for: clip)
            if !splitOptions.isEmpty {
                Menu(L("action.splitIntoStack")) {
                    ForEach(splitOptions, id: \.rule) { option in
                        let summary = SplitRule.summaryDelimiters(model.data.customSplitDelimiters)
                        let title = option.rule == .custom && !summary.isEmpty
                            ? L("action.splitCustomOption", summary, option.count)
                            : L("action.splitRuleOption", option.rule.title, option.count)
                        Button { model.splitClipIntoStack(clip, rule: option.rule) } label: {
                            Label(title, systemImage: option.rule.icon)
                        }
                    }
                }
            }
            Divider()
            Button(clip.isPinned ? L("action.unpin") : L("action.pin")) { model.togglePin(clip.id) }
            Button(L("action.saveAsSnippet")) { navigation.snippetDraft = model.snippetDraft(from: clip) }
            if let address = model.displayAddress(for: clip) {
                Button(address.isFileURL ? L("ql.revealInFinder") : L("ql.openInBrowser")) { model.openAddress(address) }
            }
            Divider()
            let targets = historyInteraction.isSelected(clip.id) && historyInteraction.selectedIDs.count > 1
                ? historyInteraction.orderedSelectedIDs()
                : [clip.id]
            if section == .trash {
                Button(targets.count > 1 ? L("action.deleteForeverMany", targets.count) : L("action.deleteForever"), role: .destructive) {
                    _ = model.permanentlyDeleteFromTrash(targets)
                    historyInteraction.resetSelection()
                }
            } else if section == .stack {
                Button(targets.count > 1 ? L("action.moveOutToTrashMany", targets.count) : L("action.moveOutToTrash"), role: .destructive) {
                    _ = model.softDeleteClips(targets, fromStackOnly: true)
                    historyInteraction.resetSelection()
                }
            } else {
                Button(targets.count > 1 ? L("action.moveToTrashMany", targets.count) : L("action.moveToTrash"), role: .destructive) {
                    _ = model.softDeleteClips(targets, fromStackOnly: false)
                    historyInteraction.resetSelection()
                }
            }
        }
        .accessibilityElement(children: .contain)
        .onAppear { model.loadDetails(for: clip) }
    }

    private func card<Trailing: View>(icon: String, iconTint: Color, title: String, detail: String,
                                      @ViewBuilder actions: () -> Trailing) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(iconTint)
                .frame(width: 34, height: 34)
                .background(iconTint.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 13.5, weight: .medium)).lineLimit(1).truncationMode(.middle)
                Text(detail).font(.system(size: 11.5)).foregroundStyle(Color.quiet).lineLimit(1)
            }
            Spacer(minLength: 6)
            actions()
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 9)
        .frame(minHeight: 56)
        .background(model.displayPreferences.cardColor, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(model.displayPreferences.edge, lineWidth: 0.75)
                .allowsHitTesting(false)
        )
        .accessibilityElement(children: .contain)
    }

    private func banner(_ title: String, action: String, symbol: String, perform: @escaping () -> Void) -> some View {
        HStack(spacing: 9) {
            Image(systemName: symbol).foregroundStyle(accent.primary).accessibilityHidden(true)
            Text(title).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button(action, action: perform)
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .font(.system(size: 12))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(accent.wash, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(accent.border, lineWidth: 0.75))
    }

    private func empty(_ title: String, detail: String, icon: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 24, weight: .regular))
                .foregroundStyle(accent.primary)
                .frame(width: 52, height: 52)
                .background(accent.wash, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)
            Text(title).font(.system(size: 15.5, weight: .semibold)).padding(.top, 2)
            Text(detail)
                .font(.system(size: 12.5))
                .foregroundStyle(Color.quiet)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 340)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func footer(left: String, keycap: String?, right: String) -> some View {
        VStack(spacing: 0) {
            Divider().opacity(0.55)
            HStack(spacing: 7) {
                Text(left).monospacedDigit()
                Spacer()
                if let keycap {
                    Text(keycap)
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.primary.opacity(0.065), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
                Text(right)
            }
            .lineLimit(1)
            .font(.system(size: 11))
            .foregroundStyle(Color.quiet)
            .padding(.horizontal, 22)
            .frame(height: 36)
        }
    }

    private func primaryButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 11)
                .frame(height: 28)
                .background(accent.buttonFill, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private func iconButton(_ icon: String, _ label: String, tint: Color = Color.quiet, action: @escaping () -> Void) -> some View {
    Button(action: action) {
        Image(systemName: icon)
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: 24, height: 24)
            .contentShape(Rectangle())
    }
    .buttonStyle(ClipboardActionStyle(cornerRadius: 6))
    .help(label)
    .accessibilityLabel(label)
}

private func rowMenu<Content: View>(accessibility: String, @ViewBuilder content: () -> Content) -> some View {
    Menu(content: content) {
        Image(systemName: "ellipsis")
            .font(.system(size: 12.5))
            .foregroundStyle(Color.quiet)
            .frame(width: 22, height: 22)
    }
    .menuStyle(.borderlessButton)
    .menuIndicator(.hidden)
    .fixedSize()
    .accessibilityLabel(accessibility)
}

// MARK: - Sheet Editors

private struct SnippetEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.woolAccent) private var accent
    @ViewState var draft: Snippet
    @ViewState private var reveal = false
    @ViewState private var failed = false
    let isNew: Bool
    var save: (Snippet) -> Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text(isNew ? L("snippetEditor.title.new") : L("snippetEditor.title.edit"))
                .font(.system(size: 18, weight: .semibold))
            TextField(L("snippetEditor.namePlaceholder"), text: $draft.name)
                .textFieldStyle(.roundedBorder)
            Picker(L("snippetEditor.kind"), selection: $draft.kind) {
                ForEach(ClipboardKind.snippetKinds) { kind in Text(kind.title).tag(kind) }
            }
            if draft.kind.isSensitive {
                HStack {
                    if reveal { TextField(L("snippetEditor.value"), text: $draft.value).textFieldStyle(.roundedBorder) }
                    else { SecureField(L("snippetEditor.value"), text: $draft.value).textFieldStyle(.roundedBorder) }
                    iconButton(reveal ? "eye.slash" : "eye", reveal ? L("snippetEditor.hideValue") : L("snippetEditor.showValue")) { reveal.toggle() }
                }
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    Text(L("snippetEditor.value")).font(.system(size: 11.5)).foregroundStyle(Color.quiet)
                    TextEditor(text: $draft.value)
                        .font(draft.kind == .code ? .system(size: 12.5, design: .monospaced) : .system(size: 13))
                        .frame(height: 92)
                        .padding(4)
                        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75))
                        .accessibilityLabel(L("snippetEditor.value"))
                }
            }
            if failed { Text(L("snippetEditor.saveFailed")).foregroundStyle(.red).font(.system(size: 12)) }
            HStack {
                Spacer()
                Button(L("common.cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(L("common.save")) {
                    draft.name = draft.name.trimmed
                    if save(draft) { dismiss() } else { failed = true }
                }
                .buttonStyle(.borderedProminent)
                .tint(accent.buttonFill)
                .keyboardShortcut(.defaultAction)
                .disabled(draft.name.trimmed.isEmpty || draft.value.trimmed.isEmpty)
            }
        }
        .padding(22)
        .frame(width: 420)
    }
}

private struct CompositionEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.woolAccent) private var accent
    @ViewState var draft: Composition
    @ViewState private var failed = false
    @ViewState private var dragList = UUID()
    let isNew: Bool
    let snippets: [Snippet]
    var save: (Composition) -> Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(isNew ? L("comboEditor.title.new") : L("comboEditor.title.edit"))
                .font(.system(size: 18, weight: .semibold))
            TextField(L("comboEditor.namePlaceholder"), text: $draft.name)
                .textFieldStyle(.roundedBorder)
            HStack {
                Text(L("comboEditor.count", draft.components.count, Composition.limit))
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(Color.quiet)
                Spacer()
                let available = snippets.filter { !draft.components.contains($0.id) }
                Menu(L("comboEditor.addSnippet")) {
                    ForEach(available) { snippet in
                        Button { draft.components.append(snippet.id) } label: {
                            Label(snippet.name, systemImage: snippet.kind.icon)
                        }
                    }
                }
                .fixedSize()
                .disabled(available.isEmpty || draft.components.count >= Composition.limit)
            }
            if draft.components.isEmpty {
                Text(L("comboEditor.emptyHint"))
                    .foregroundStyle(Color.quiet)
                    .font(.system(size: 12.5))
                    .frame(maxWidth: .infinity, minHeight: 100)
                    .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(Array(draft.components.enumerated()), id: \.element) { index, id in
                            if let snippet = snippets.first(where: { $0.id == id }) {
                                HStack(spacing: 6) {
                                    Text("\(index + 1)")
                                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(accent.primary)
                                        .frame(width: 20, height: 20)
                                        .background(accent.wash, in: Circle())
                                    Image(systemName: snippet.kind.icon)
                                        .foregroundStyle(snippet.kind.badgeTint)
                                        .frame(width: 18)
                                    Text(snippet.name).lineLimit(1)
                                    Spacer()
                                    ReorderHandle(payload: RowReorder(list: dragList, item: id), label: snippet.name)
                                        .accessibilityAction(named: Text(L("comboEditor.moveUp"))) { draft.move(id, by: -1) }
                                        .accessibilityAction(named: Text(L("comboEditor.moveDown"))) { draft.move(id, by: 1) }
                                    iconButton("minus.circle", L("comboEditor.removeSnippet", snippet.name)) {
                                        draft.components.removeAll { $0 == id }
                                    }
                                }
                                .font(.system(size: 12.5))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 6)
                                .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .modifier(ReorderDestination(list: dragList, target: id) { dragged, target in
                                    withAnimation(.easeInOut(duration: 0.16)) {
                                        draft.components = RowReorder.move(dragged, onto: target, in: draft.components)
                                    }
                                })
                            }
                        }
                    }
                }
                .frame(height: min(CGFloat(draft.components.count * 44), 220))
            }
            if failed { Text(L("snippetEditor.saveFailed")).foregroundStyle(.red).font(.system(size: 12)) }
            HStack {
                Spacer()
                Button(L("common.cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(L("common.save")) {
                    draft.name = draft.name.trimmed
                    if save(draft) { dismiss() } else { failed = true }
                }
                .buttonStyle(.borderedProminent)
                .tint(accent.buttonFill)
                .keyboardShortcut(.defaultAction)
                .disabled(draft.name.trimmed.isEmpty || !(1...Composition.limit).contains(draft.components.count))
            }
        }
        .padding(22)
        .frame(width: 465)
    }
}
