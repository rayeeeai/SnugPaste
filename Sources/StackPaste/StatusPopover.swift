import AppKit
import SwiftUI

struct StatusPopover: View {
    @ObservedObject var model: ClipboardModel
    let open: (WorkspaceSection) -> Void
    let edit: (Clip?) -> Void
    let createSnippet: (Clip) -> Void
    let requestAccess: () -> Void
    let quit: () -> Void
    let close: () -> Void
    let transfer: (ArchiveAction) -> Void
    let size: CGSize
    @ObservedObject var interaction: HistoryInteraction
    let paste: (Clip) -> Void

    @ViewState private var scope = Scope.current
    @ViewState private var search = ""
    @ViewState private var dragList = UUID()
    @ViewState private var filter = Filter.all
    @ViewState private var hovered: UUID?
    @FocusState private var searchFocused: Bool

    private var accent: AccentTheme { model.displayPreferences.accent }

    private enum Scope: String, CaseIterable, Identifiable {
        case current, history, compositions
        var id: Self { self }
    }

    private enum Filter: String, CaseIterable, Identifiable {
        case all, pinned, today, text, link, code, image, file, email, color
        var id: Self { self }

        var title: String {
            switch self {
            case .all: return L("filter.all")
            case .pinned: return L("filter.pinned")
            case .today: return L("filter.today")
            case .text: return L("kind.text")
            case .link: return L("kind.link")
            case .code: return L("kind.code")
            case .image: return L("kind.image")
            case .file: return L("kind.file")
            case .email: return L("kind.email")
            case .color: return L("kind.color")
            }
        }

        var icon: String {
            switch self {
            case .all: return "line.3.horizontal.decrease"
            case .pinned: return "star.fill"
            case .today: return "calendar"
            case .text: return "text.alignleft"
            case .link: return "globe"
            case .code: return "chevron.left.forwardslash.chevron.right"
            case .image: return "photo"
            case .file: return "doc"
            case .email: return "envelope"
            case .color: return "paintpalette"
            }
        }

        func includes(_ clip: Clip) -> Bool {
            switch self {
            case .all: return true
            case .pinned: return clip.isPinned
            case .today: return Calendar.current.isDateInToday(clip.date)
            case .text: return [.text, .phone, .identity, .bank].contains(clip.displayKind)
            case .link: return clip.displayKind == .link
            case .code: return clip.displayKind == .code
            case .image: return clip.displayKind == .image
            case .file: return clip.displayKind == .file
            case .email: return clip.displayKind == .email
            case .color: return clip.displayKind == .color
            }
        }
    }

    var body: some View {
        let top = model.data.stack.last
        let clips = visibleClips
        VStack(spacing: 0) {
            toolbar
            if model.needsAccessibility || model.clipboardDenied || !model.vaultAvailable {
                permissionRow
            }
            if scope == .current && model.data.mode == .stack {
                stackControlStrip
            }
            if interaction.selectedIDs.count > 1 && scope != .compositions {
                popoverMultiSelectBar
            }
            Divider().opacity(0.6)

            Group {
                if scope == .compositions {
                    compositionsList
                } else if clips.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: search.trimmed.isEmpty ? "tray" : "magnifyingglass")
                            .font(.system(size: 22))
                            .foregroundStyle(Color.quiet)
                        Text(emptyMessage)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Color.quiet)
                        if scope == .current && model.data.mode == .stack && search.trimmed.isEmpty && filter == .all {
                            Text(L("popover.stackGuide", model.data.stackOrder.title))
                                .font(.system(size: 11))
                                .foregroundStyle(Color.subtle)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 28)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    HistoryViewport(interaction: interaction, items: clips.map(\.id), deleteScope: activeDeleteScope) {
                        LazyVStack(spacing: 3) {
                            ForEach(Array(clips.enumerated()), id: \.element.id) { index, clip in
                                let isTop = scope == .current && model.data.mode == .stack && clip.id == top
                                let orderNum = scope == .current && model.data.mode == .stack ? index + 1 : nil
                                let item = row(clip, top: isTop, orderNumber: orderNum)
                                    .historyRowFrame(clip.id, in: interaction)
                                Group {
                                    if canReorder {
                                        item.modifier(ReorderDestination(list: dragList, target: clip.id) { dragged, target in
                                            let visible = visibleClips.map(\.id)
                                            withAnimation(.easeInOut(duration: 0.16)) {
                                                model.reorderStack(RowReorder.move(dragged, onto: target, in: visible))
                                            }
                                        })
                                    } else {
                                        item
                                    }
                                }
                                .id(clip.id)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                    }
                    .clipped()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider().opacity(0.6)
            footerBar(count: scope == .compositions ? model.data.compositions.count : clips.count)
        }
        .frame(width: size.width, height: size.height)
        .background(FrostedSurface(material: .popover))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75)
                .allowsHitTesting(false)
        )
        .foregroundStyle(Color.ink)
        .environment(\.woolAccent, accent)
        .environment(\.locale, model.displayPreferences.language.locale)
        .id(model.displayPreferences.language)
        .onChange(of: scope) { _ in interaction.resetSelection() }
        .onChange(of: search) { _ in interaction.resetSelection() }
        .onChange(of: filter) { _ in interaction.resetSelection() }
        .onChange(of: interaction.navigationTick) { _ in hovered = nil }
    }

    // MARK: - Header Toolbar

    private var toolbar: some View {
        VStack(spacing: 9) {
            HStack(spacing: 8) {
                ModeSelector(selection: model.data.mode, select: { model.setMode($0) }, compact: true)
                    .disabled(!model.vaultAvailable)
                Spacer(minLength: 4)
                Button { open(.stack) } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "macwindow").font(.system(size: 12, weight: .medium))
                        Text(L("popover.home")).font(.system(size: 11.5, weight: .medium)).lineLimit(1).fixedSize()
                    }
                    .foregroundStyle(Color.quiet)
                    .padding(.horizontal, 4)
                }
                .buttonStyle(ClipboardActionStyle())
                .help(L("popover.openMainHelp"))

                Menu {
                    Button(L("popover.openSettings")) { open(.settings) }
                    Divider()
                    if model.data.mode == .stack {
                        Picker(L("prefs.order.title"), selection: Binding(get: { model.data.stackOrder }, set: model.setStackOrder)) {
                            ForEach(StackOrder.allCases) { order in Text(order.shortTitle).tag(order) }
                        }
                        Picker(L("prefs.dupPolicy.title"), selection: Binding(get: { model.data.stackDuplicatePolicy }, set: model.setStackDuplicatePolicy)) {
                            ForEach(StackDuplicatePolicy.allCases) { policy in Text(policy.title).tag(policy) }
                        }
                        Picker(L("prefs.pasteStyle.title"), selection: Binding(get: { model.data.pasteTextStyle }, set: model.setPasteTextStyle)) {
                            ForEach(PasteTextStyle.allCases) { style in Text(style.title).tag(style) }
                        }
                        Picker(L("prefs.splitRule.title"), selection: Binding(get: { model.data.splitRule }, set: model.setSplitRule)) {
                            ForEach(SplitRule.allCases) { rule in Text(rule.title).tag(rule) }
                        }
                        Toggle(L("prefs.autoReturn.title"), isOn: Binding(get: { model.data.autoReturnToClassicWhenEmpty }, set: model.setAutoReturnToClassic))
                        Divider()
                    }
                    Button(model.data.desktopPet ? L("menu.pet.hide") : L("menu.pet.show")) { model.setDesktopPet(!model.data.desktopPet) }
                    Button(L("popover.checkShortcuts"), action: requestAccess)
                    Divider()
                    Button(L("prefs.backup.import")) { transfer(.importFile) }
                    Button(L("prefs.backup.export")) { transfer(.exportFile) }
                    Divider()
                    Button(L("menu.quit"), action: quit)
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 15))
                        .foregroundStyle(Color.quiet)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel(L("common.moreActions"))
            }

            // Search + Filter + Quick Add
            HStack(spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Color.quiet)
                    TextField(scope == .compositions ? L("popover.searchCombos") : L("popover.searchAll"), text: $search)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .focused($searchFocused)
                    if !search.isEmpty {
                        Button { search = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11.5))
                                .foregroundStyle(Color.quiet)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L("common.clearSearch"))
                    }
                }
                .padding(.horizontal, 8)
                .frame(height: 28)
                .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                if scope != .compositions {
                    Menu {
                        ForEach(Filter.allCases) { item in
                            Button { filter = item } label: {
                                Label(item == .all ? L("filter.allTypes") : item.title,
                                      systemImage: filter == item ? "checkmark" : item.icon)
                            }
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: filter.icon).font(.system(size: 11, weight: .medium))
                            if filter != .all {
                                Text(filter.title).font(.system(size: 10.5, weight: .medium))
                            }
                        }
                        .foregroundStyle(filter == .all ? Color.quiet : accent.primary)
                        .padding(.horizontal, 7)
                        .frame(height: 28)
                        .background(filter == .all ? Color.primary.opacity(0.055) : accent.wash,
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help(L("popover.filterByType"))
                }

                Button { edit(nil) } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(accent.primary)
                        .frame(width: 28, height: 28)
                        .background(accent.wash, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .help(L("editor.title.new"))
                .accessibilityLabel(L("editor.title.new"))
            }

            // Clean Apple Segmented Scope Control
            HStack(spacing: 2) {
                scopePill(.current, title: model.data.mode == .stack
                          ? L("popover.scope.queued") + (model.data.stack.isEmpty ? "" : " (\(model.data.stack.count))")
                          : L("popover.scope.currentClip"))
                scopePill(.history, title: L("popover.scope.history"))
                scopePill(.compositions, title: L("popover.scope.combos"))
            }
            .padding(2.5)
            .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .padding(.horizontal, 12)
        .padding(.top, 11)
        .padding(.bottom, 9)
    }

    private func scopePill(_ target: Scope, title: String) -> some View {
        let active = scope == target
        return Button {
            withAnimation(.easeOut(duration: 0.14)) { scope = target }
        } label: {
            Text(title)
                .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                .foregroundStyle(active ? Color.ink : Color.quiet)
                .frame(maxWidth: .infinity)
                .frame(height: 23)
                .background {
                    if active {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color(nsColor: .controlBackgroundColor))
                            .shadow(color: .black.opacity(0.07), radius: 1.5, y: 0.5)
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private var stackControlStrip: some View {
        HStack(spacing: 6) {
            Button { model.toggleStackOrder() } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.up.arrow.down").font(.system(size: 9.5, weight: .semibold))
                    Text(model.data.stackOrder.title).font(.system(size: 10.5, weight: .medium))
                }
                .foregroundStyle(accent.primary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(accent.wash, in: Capsule())
            }
            .buttonStyle(.plain)
            .help(L("popover.orderHelp"))

            Menu {
                Button { model.setSplitRule(.off) } label: {
                    Label(L("split.off"), systemImage: model.data.splitRule == .off ? "checkmark" : "rectangle")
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
                    open(.settings)
                } label: {
                    Label(L("popover.splitCustomMenu"), systemImage: "slider.horizontal.3")
                }
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: model.data.splitRule.icon).font(.system(size: 9.5))
                    Text(model.data.splitRule.pillTitle(customDelimiters: model.data.customSplitDelimiters))
                        .font(.system(size: 10.5, weight: .medium))
                    Image(systemName: "chevron.down").font(.system(size: 7.5, weight: .semibold)).opacity(0.65)
                }
                .foregroundStyle(model.data.splitRule != .off ? accent.primary : Color.quiet)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(model.data.splitRule != .off ? accent.wash : Color.primary.opacity(0.05), in: Capsule())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help(model.data.splitRule.detail)

            Spacer()

            if !model.data.stack.isEmpty {
                Button(L("common.clear")) { model.clearStack() }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Color.quiet)
                    .help(L("popover.clearStackHelp"))
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 7)
    }

    private var permissionRow: some View {
        HStack(spacing: 7) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .foregroundStyle(accent.primary)
            Button(permissionText, action: requestAccess)
                .buttonStyle(.plain)
                .lineLimit(1)
                .foregroundStyle(Color.ink)
            Spacer(minLength: 2)
            if model.needsAccessibility && !model.data.stack.isEmpty {
                Button(L("popover.stageManual")) { if model.stageTopForStandardPaste() { close() } }
                    .buttonStyle(.plain)
                    .fontWeight(.semibold)
                    .foregroundStyle(accent.primary)
            }
        }
        .font(.system(size: 11))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(accent.wash, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.bottom, 7)
    }

    private var permissionText: String {
        if !model.vaultAvailable { return L("popover.warn.vault") }
        if model.clipboardDenied { return L("popover.warn.clip") }
        if model.keyboardStatus.secureInput { return L("popover.warn.secure") }
        return L("popover.warn.tap")
    }

    // MARK: - Quick Compositions Tab

    private var compositionsList: some View {
        let keyword = search.trimmed
        let items = model.data.compositions.filter { keyword.isEmpty || $0.name.localizedCaseInsensitiveContains(keyword) }
        return Group {
            if items.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "rectangle.stack")
                        .font(.system(size: 22))
                        .foregroundStyle(Color.quiet)
                    Text(model.data.compositions.isEmpty ? L("popover.combos.empty") : L("popover.combos.noMatch"))
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color.quiet)
                    Button(L("popover.combos.create")) { open(.compositions) }
                        .controlSize(.small)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(items) { composition in
                            let parts = model.resolved(composition)
                            let ready = (1...Composition.limit).contains(parts.count)
                            HStack(spacing: 10) {
                                Image(systemName: "rectangle.stack.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(accent.primary)
                                    .frame(width: 30, height: 30)
                                    .background(accent.wash, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(composition.name)
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .lineLimit(1)
                                    Text(parts.isEmpty ? L("popover.combos.noParts") : parts.map(\.name).joined(separator: " → "))
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(Color.quiet)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 4)
                                Button(L("popover.combos.queueBtn")) {
                                    model.copyComposition(composition)
                                    close()
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(accent.buttonFill)
                                .controlSize(.small)
                                .disabled(!ready)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 9)
                            .background(Color(nsColor: .controlBackgroundColor).opacity(0.75),
                                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.75)
                            )
                        }
                    }
                    .padding(10)
                }
            }
        }
    }

    // MARK: - Clip Rows

    private var popoverMultiSelectBar: some View {
        let ids = interaction.orderedSelectedIDs()
        return HStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 11))
                .foregroundStyle(accent.primary)
            Text(L("popover.selectedCount", ids.count))
                .font(.system(size: 11, weight: .semibold))
                .monospacedDigit()
            Spacer()
            Button {
                if activeDeleteScope == .stack {
                    _ = model.softDeleteClips(ids, fromStackOnly: true)
                } else if activeDeleteScope == .history {
                    _ = model.softDeleteClips(ids, fromStackOnly: false)
                }
                interaction.resetSelection()
            } label: {
                Text(L("popover.deleteKey"))
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Color(nsColor: .systemRed))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(Color(nsColor: .systemRed).opacity(0.1), in: Capsule())
            }
            .buttonStyle(.plain)
            Button(L("common.cancel")) { interaction.resetSelection() }
                .buttonStyle(.plain)
                .font(.system(size: 10.5))
                .foregroundStyle(Color.quiet)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(accent.wash)
    }

    private var activeDeleteScope: DeleteScope {
        if scope == .history { return .history }
        if scope == .current && model.data.mode == .stack { return .stack }
        return .none
    }

    private var canReorder: Bool { scope == .current && model.data.mode == .stack }

    private var visibleClips: [Clip] {
        let entries: [Clip]
        if scope == .history { entries = model.history }
        else if model.data.mode == .stack { entries = model.stack }
        else { entries = [model.currentClip].compactMap { $0 } }
        return entries.filter { filter.includes($0) && $0.matches(search.trimmed) }
    }

    private var emptyMessage: String {
        if !search.trimmed.isEmpty || filter != .all { return L("popover.empty.noMatch") }
        if scope == .history { return L("popover.empty.noHistory") }
        return model.data.mode == .stack ? L("popover.empty.stackEmpty") : L("popover.empty.classicEmpty")
    }

    private func row(_ clip: Clip, top: Bool, orderNumber: Int?) -> some View {
        let pending = model.data.stack.contains(clip.id)
        let selected = interaction.isSelected(clip.id)
        let highlighted = hovered == clip.id
        let primaryText = (clip.displayKind == .link ? clip.pageTitle : nil) ?? clip.title

        return HStack(spacing: 8) {
            HStack(spacing: 8) {
                if interaction.selectedIDs.count > 1 {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(selected ? accent.primary : Color.subtle.opacity(0.65))
                }
                if let orderNumber {
                    Text("\(orderNumber)")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(top ? .white : Color.quiet)
                        .frame(width: 18, height: 18)
                        .background(top ? accent.buttonFill : Color.primary.opacity(0.08), in: Circle())
                }
                ClipSourceBadge(icon: model.appIcon(for: clip), clip: clip, size: 28)
                if clip.displayKind == .image { ClipPreview(model: model, clip: clip, width: 54, height: 36) }
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        if clip.isPinned {
                            Image(systemName: "star.fill")
                                .font(.system(size: 9))
                                .foregroundStyle(.orange)
                        }
                        Text(primaryText)
                            .font(clip.displayKind == .code
                                  ? .system(size: 11.5, weight: .medium, design: .monospaced)
                                  : .system(size: 12.5, weight: .medium))
                            .lineLimit(2)
                    }
                    HStack(spacing: 4) {
                        if let address = model.displayAddress(for: clip) {
                            Text(ClipboardPayload.displayAddress(address))
                                .lineLimit(1)
                                .truncationMode(.middle)
                        } else {
                            Text(clip.source).lineLimit(1)
                        }
                        if let mode = clip.copiedInMode, scope == .history {
                            Text("· \(mode == .stack ? L("mode.stack.short") : L("mode.classic.short"))")
                        }
                    }
                    .font(.system(size: 10))
                    .foregroundStyle(Color.quiet)
                }
                Spacer(minLength: 2)
            }
            .frame(minHeight: 38)
            .contentShape(Rectangle())
            .onTapGesture {
                let modifiers = NSEvent.modifierFlags
                searchFocused = false
                NSApp.keyWindow?.makeFirstResponder(nil)
                if interaction.handleTap(on: clip, modifiers: modifiers, resolve: { model.record($0) }) {
                    if scope == .history { paste(clip) }
                    else { model.copyClip(clip) }
                }
            }

            // Right trailing metadata / hover quick actions
            if highlighted || selected {
                HStack(spacing: 2) {
                    miniAction("eye", title: clip.displayKind == .link ? L("action.previewWeb") : L("action.quickLook")) {
                        searchFocused = false
                        interaction.select(clip)
                        interaction.preview = interaction.preview?.id == clip.id ? nil : clip
                    }
                    miniAction("arrow.down.to.line", title: L("action.pasteToCursorKey")) {
                        paste(clip)
                    }
                }
            } else {
                VStack(alignment: .trailing, spacing: 3) {
                    if let number = interaction.number(for: clip.id) {
                        ShortcutBadge(number: number)
                    } else {
                        Text(clip.date, format: .dateTime.hour().minute())
                            .font(.system(size: 9.5))
                            .foregroundStyle(Color.quiet)
                            .monospacedDigit()
                    }
                    if pending && model.data.uses(for: clip.id) > 1 {
                        PasteUsesLabel(count: model.data.uses(for: clip.id))
                    } else if top {
                        Text(L("popover.nextBadge"))
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(accent.primary)
                    } else if clip.totalCopies > 1 && (scope == .history || model.data.mode == .classic) {
                        CopyCountBadge(count: clip.totalCopies)
                    }
                }
                .frame(minWidth: 48, alignment: .trailing)
            }

            if canReorder {
                ReorderHandle(payload: RowReorder(list: dragList, item: clip.id), label: clip.title)
            }

            Menu {
                Button(clip.displayKind == .link ? L("action.previewWeb") : L("action.quickLook")) {
                    searchFocused = false
                    interaction.select(clip)
                    interaction.preview = clip
                }
                Button(L("action.pasteToCursor")) { paste(clip) }
                Divider()
                Button(L("common.copy")) { model.copyClip(clip) }
                if [.text, .code, .other].contains(clip.displayKind) {
                    Button(L("action.copyPlainText")) { model.copyPlainText(clip) }
                    Button(L("action.mergeLines")) { model.copyMergedLines(clip) }
                }
                if !pending { Button(L("ql.btn.queueTop")) { model.queueClip(clip) } }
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
                if top {
                    Button(L("action.stageToClipboard")) { if model.stageTopForStandardPaste() { close() } }
                }
                Divider()
                Button(clip.isPinned ? L("action.unpin") : L("action.pin")) { model.togglePin(clip.id) }
                Button(L("action.saveAsSnippet")) { createSnippet(clip) }
                if pending {
                    Button(L("action.usesPlus")) { model.adjustUses(for: clip.id, delta: 1) }
                    if model.data.uses(for: clip.id) > 1 {
                        Button(L("action.usesMinus")) { model.adjustUses(for: clip.id, delta: -1) }
                    }
                    Button(L("action.editItem")) { edit(clip) }
                    Button(L("action.removeFromStack")) { model.removeFromStack(clip.id) }
                }
                if let address = model.displayAddress(for: clip) {
                    Divider()
                    Button(address.isFileURL ? L("ql.revealInFinder") : L("ql.openInBrowser")) { model.openAddress(address) }
                }
                if activeDeleteScope != .none {
                    Divider()
                    Button(activeDeleteScope == .stack ? L("action.moveOutToTrash") : L("action.moveToTrash"), role: .destructive) {
                        _ = model.softDeleteClips([clip.id], fromStackOnly: activeDeleteScope == .stack)
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color.quiet)
                    .frame(width: 18, height: 22)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(L("common.moreActions"))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6.5)
        .frame(minHeight: 50)
        .background(
            selected ? accent.wash
            : highlighted ? Color.primary.opacity(0.055)
            : Color.clear,
            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(selected ? accent.primary.opacity(0.6) : .clear, lineWidth: 1.1)
                .allowsHitTesting(false)
        )
        .onHover { inside in
            if inside { hovered = clip.id }
            else if hovered == clip.id { hovered = nil }
        }
        .onAppear { model.loadDetails(for: clip) }
    }

    private func miniAction(_ icon: String, title: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Image(systemName: icon)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(accent.primary)
                .frame(width: 22, height: 22)
        }
        .buttonStyle(ClipboardActionStyle(cornerRadius: 5))
        .help(title)
        .accessibilityLabel(title)
    }

    // MARK: - Footer

    private func footerBar(count: Int) -> some View {
        HStack(spacing: 8) {
            Button { open(.trash) } label: {
                HStack(spacing: 3) {
                    Image(systemName: "trash")
                        .font(.system(size: 11.5))
                    if !model.data.trash.isEmpty {
                        Text("\(model.data.trash.count)")
                            .font(.system(size: 10.5, weight: .medium))
                            .monospacedDigit()
                    }
                }
                .foregroundStyle(model.trashIsFull ? .orange : Color.quiet)
            }
            .buttonStyle(.borderless)
            .help(L("popover.trashHelp", model.data.trash.count))

            Button(L("common.undo")) { _ = model.undoLastAction() }
                .buttonStyle(.borderless)
                .disabled(!model.canUndo)
                .foregroundStyle(!model.canUndo ? Color.subtle : Color.quiet)
                .help(L("popover.undoHelp"))

            Spacer(minLength: 4)

            Text(model.message ?? (scope == .compositions ? L("popover.footer.combos", count) : L("popover.footer.keys")))
                .lineLimit(1)
                .foregroundStyle(model.message != nil ? accent.primary : Color.quiet)
        }
        .font(.system(size: 11, weight: .medium))
        .padding(.horizontal, 12)
        .frame(height: 34)
    }
}
