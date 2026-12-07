import AppKit
import SwiftUI

typealias ViewState<Value> = SwiftUI.State<Value>

enum WorkspaceSection: String, CaseIterable {
    case stack = "粘贴栈"
    case history = "复制历史"
    case snippets = "常用组件"
    case compositions = "粘贴组合"
    case trash = "回收站"
    case settings = "偏好设置"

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
        case .stack: return "连续复制后按顺序逐项粘贴，支持 Shift 多选、⌫ 移出与 ⌘Z 撤销"
        case .history: return "空格快速预览（链接支持网页预览），Shift 多选 · ⌫ 删除 · ⌘Z 撤销"
        case .snippets: return "保存开票信息、邮箱、地址等常用字段，随时一键复制或编组"
        case .compositions: return "将多个组件按表单顺序编组，一键入栈连续填表"
        case .trash: return "已删除与已出栈的记录暂存于此，可随时恢复或按 ⌘Z 撤销"
        case .settings: return "外观、模式隔离策略、拆分规则、快捷键与桌面小羊"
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
                    banner("本机资料库暂不可用", action: "重试", symbol: "lock.fill") { model.loadLibrary() }
                        .padding(.horizontal, 22).padding(.top, 12)
                } else if model.clipboardDenied {
                    banner("系统剪贴板访问已关闭", action: "打开系统设置", symbol: "clipboard") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension")!)
                    }
                    .padding(.horizontal, 22).padding(.top, 12)
                } else if (section == .stack || section == .compositions) && model.needsAccessibility {
                    banner(model.keyboardStatus.secureInput ? "安全输入正在运行，可能阻止全局 ⌘V" : "⌘V 尚未接管，需要辅助功能权限",
                           action: "检查权限", symbol: "keyboard") { requestAccess() }
                        .padding(.horizontal, 22).padding(.top, 12)
                }

                if let message = model.message {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(accent.primary)
                        Text(message).lineLimit(1)
                        Spacer()
                        iconButton("xmark", "关闭消息") { model.message = nil }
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
        .overlay {
            if section.supportsQuickLook, let clip = historyInteraction.preview {
                ZStack {
                    Color.black.opacity(0.18)
                        .ignoresSafeArea()
                        .onTapGesture { historyInteraction.preview = nil }
                    let isLarge = clip.displayKind == .link || clip.displayKind == .image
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
        }
        .sheet(item: $navigation.snippetDraft) { snippet in
            SnippetEditor(draft: snippet,
                          isNew: !model.data.snippets.contains { $0.id == snippet.id },
                          save: model.saveSnippet)
                .environment(\.woolAccent, accent)
        }
        .sheet(item: $editingComposition) { composition in
            CompositionEditor(draft: composition,
                              isNew: !model.data.compositions.contains { $0.id == composition.id },
                              snippets: model.data.snippets,
                              save: model.saveComposition)
                .environment(\.woolAccent, accent)
        }
        .confirmationDialog(clearTitle, isPresented: Binding(
            get: { confirmClear != nil }, set: { if !$0 { confirmClear = nil } }
        ), titleVisibility: .visible, presenting: confirmClear) { target in
            switch target {
            case .stack:
                Button("清空粘贴栈", role: .destructive) { model.clearStack() }
                Button("取消", role: .cancel) {}
            case .trash:
                Button("倾倒回收站（保留出栈历史）") { model.emptyTrash(deleteFromHistory: false) }
                Button("倾倒并永久删除所有历史", role: .destructive) { model.emptyTrash(deleteFromHistory: true) }
                Button("取消", role: .cancel) {}
            default:
                Button("永久清空历史", role: .destructive) { model.clearHistory() }
                Button("取消", role: .cancel) {}
            }
        } message: { target in
            switch target {
            case .stack: Text("待粘贴队列会清空，原始复制历史仍保留，按 ⌘Z 可撤销。")
            case .trash: Text("已删除的记录会被永久清理；推荐保留出栈历史，若需释放大图片空间可选择全部删除。")
            default: Text("历史、粘贴栈和回收站中的记录将被永久删除。")
            }
        }
        .confirmationDialog("删除组件？", isPresented: Binding(
            get: { confirmSnippet != nil }, set: { if !$0 { confirmSnippet = nil } }
        ), titleVisibility: .visible, presenting: confirmSnippet) { snippet in
            Button("删除组件", role: .destructive) { model.deleteSnippet(snippet.id) }
            Button("取消", role: .cancel) {}
        } message: { snippet in
            Text("「\(snippet.name)」也会从包含它的粘贴组合中移除。")
        }
    }

    private var clearTitle: String {
        switch confirmClear {
        case .stack: return "清空粘贴栈？"
        case .trash: return "倾倒回收站？"
        default: return "清空所有复制历史？"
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
                    Text("贴贴").font(.system(size: 15, weight: .semibold))
                    Text("WoolClip").font(.system(size: 10, weight: .medium)).foregroundStyle(Color.quiet)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.top, 38)
            .padding(.bottom, 16)
            .background(WindowDragArea())

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    sidebarGroup("剪贴板", items: [.stack, .history])
                    sidebarGroup("复用与回收", items: [.snippets, .compositions, .trash])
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
                    Text(model.preview ? "示例模式" : active ? "本地加密已开启" : "资料库受限")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.quiet)
                        .lineLimit(1)
                    Spacer()
                    Menu {
                        Button("导入 JSON…") { transfer(.importFile) }
                        Button("导出备份…") { transfer(.exportFile) }
                    } label: {
                        Image(systemName: "tray.and.arrow.down")
                            .font(.system(size: 12))
                            .foregroundStyle(Color.quiet)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .disabled(!model.vaultAvailable)
                    .help("导入或导出数据")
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
                Text(item.rawValue)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color.ink : Color.ink.opacity(0.84))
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
                    Text(section.rawValue)
                        .font(.system(size: 16, weight: .semibold))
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
                     ? "当前为传统模式，粘贴栈已暂停保留，切回栈模式即可继续"
                     : section.subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.quiet)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            ModeSelector(selection: model.data.mode, select: { model.setMode($0) })
                .disabled(!model.vaultAvailable)

            if section == .stack {
                primaryButton("新增", icon: "plus") { navigation.draft = model.draft(for: nil) }
                    .disabled(!model.vaultAvailable)
            } else if section == .snippets {
                primaryButton("新建组件", icon: "plus") { navigation.snippetDraft = Snippet() }
                    .disabled(!model.vaultAvailable)
            } else if section == .compositions, !model.data.snippets.isEmpty {
                primaryButton("新建组合", icon: "plus") { editingComposition = Composition() }
                    .disabled(!model.vaultAvailable)
            } else if section == .trash, !model.data.trash.isEmpty {
                Button("清空回收站") { confirmClear = .trash }
                    .controlSize(.regular)
            }
        }
        .padding(.horizontal, 22)
        .frame(height: 58)
        .background(WindowDragArea())
    }

    private var toolbarCountBadge: String? {
        switch section {
        case .stack: return model.data.stack.isEmpty ? nil : "\(model.data.stack.count) 项"
        case .history: return model.history.isEmpty ? nil : "\(model.history.count) 条"
        case .snippets: return model.data.snippets.isEmpty ? nil : "\(model.data.snippets.count) 个"
        case .compositions: return model.data.compositions.isEmpty ? nil : "\(model.data.compositions.count) 组"
        case .trash: return model.data.trash.isEmpty ? nil : "\(model.data.trash.count) 张"
        case .settings: return nil
        }
    }

    // MARK: - Stack View

    private var stackView: some View {
        let stack = model.stack
        let matches = stack.filter { $0.matches(stackSearch.trimmed) }
        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                searchField("搜索待粘贴项", text: $stackSearch)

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
                .help("点击切换出栈顺序：后进先出（栈）或先进先出（队列）")

                // Split Rule Dropdown Pill (Off / Line / Paragraph / Sentence / Tab / Custom)
                Menu {
                    Button { model.setSplitRule(.off) } label: {
                        Label("不自动拆分（整段入栈）", systemImage: model.data.splitRule == .off ? "checkmark" : "rectangle")
                    }
                    Divider()
                    ForEach(SplitRule.activeCases) { rule in
                        let summary = SplitRule.summaryDelimiters(model.data.customSplitDelimiters)
                        let label = rule == .custom && !summary.isEmpty
                            ? "\(rule.title)（\(summary)）"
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
                        Label("自定义拆分符号组…", systemImage: "slider.horizontal.3")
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
                        Text("手动取出")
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
                        Text("清空")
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
                empty(stack.isEmpty ? "粘贴栈为空" : "没有匹配的待粘贴项",
                      detail: stack.isEmpty
                        ? "在任意应用中连续复制多条内容，再按 ⌘V 依次粘贴；点击右上角「新增」也可手动添加。"
                        : "试试更换关键词。",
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
                                            }.buttonStyle(.plain).help("粘贴次数 -1")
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
                                            }.buttonStyle(.plain).help("粘贴次数 +1")
                                        }
                                    }
                                } else if isNext {
                                    Text("下一项")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(accent.primary)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2.5)
                                        .background(accent.wash, in: Capsule())
                                }
                                if hoveredID == clip.id || isSelected {
                                    iconButton("doc.on.doc", "复制到剪贴板") { model.copyClip(clip) }
                                    iconButton("eye", clip.displayKind == .link ? "预览网页（空格）" : "快速预览（空格）") {
                                        searchFocused = false
                                        historyInteraction.select(clip)
                                        historyInteraction.preview = clip
                                    }
                                    iconButton("pencil", "编辑内容与次数") { navigation.draft = model.draft(for: clip) }
                                    iconButton("minus.circle", "移出粘贴栈") { model.removeFromStack(clip.id) }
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

            footer(left: "\(matches.count) 项待粘贴 · \(model.data.stackOrder.title)",
                   keycap: "⌘ V",
                   right: model.data.mode == .stack
                       ? (model.data.autoReturnToClassicWhenEmpty ? "依次粘贴 · 贴完自动切回传统模式" : "依次粘贴 · 空格预览 · 拖动调序")
                       : "传统模式中 · 粘贴栈已暂停")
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
                    searchField("搜索内容、网页标题、来源应用或网址", text: $search)

                    // Mode origin filter (Unified history with optional mode filter)
                    Menu {
                        Button { modeFilter = nil } label: { Label("全部模式来源", systemImage: modeFilter == nil ? "checkmark" : "circle.grid.2x2") }
                        Divider()
                        Button { modeFilter = .stack } label: { Label("仅栈模式复制", systemImage: modeFilter == .stack ? "checkmark" : "square.stack.3d.up") }
                        Button { modeFilter = .classic } label: { Label("仅传统模式复制", systemImage: modeFilter == .classic ? "checkmark" : "doc.on.clipboard") }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "line.3.horizontal.decrease.circle")
                                .font(.system(size: 11.5))
                            Text(modeFilter == nil ? "全部来源" : modeFilter == .stack ? "栈模式" : "传统模式")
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
                            Button("清空复制历史…", role: .destructive) { confirmClear = .history }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .font(.system(size: 15))
                                .foregroundStyle(Color.quiet)
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize()
                        .accessibilityLabel("历史操作")
                    }
                }

                // Clean horizontal category filter pills
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        filterChip("全部", icon: nil, active: filter == nil && !onlyPinned && !onlySensitive) {
                            filter = nil
                            onlyPinned = false
                            onlySensitive = false
                        }
                        filterChip("收藏", icon: "star.fill", active: onlyPinned, tint: .orange) {
                            onlyPinned.toggle()
                        }
                        ForEach([ClipboardKind.text, .link, .code, .image, .file, .email, .color], id: \.self) { kind in
                            filterChip(kind.title, icon: kind.icon, active: filter == kind) {
                                onlySensitive = false
                                filter = filter == kind ? nil : kind
                            }
                        }
                        filterChip("敏感", icon: "lock.shield", active: onlySensitive, tint: Color(nsColor: .systemOrange)) {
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
                empty(model.history.isEmpty ? "还没有剪贴记录" : "没有匹配的记录",
                      detail: model.history.isEmpty ? "你在栈模式和传统模式复制的内容都会统一归档在这里。" : "试试清除筛选条件或更换关键词。",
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
                                               clip.isPinned ? "取消收藏" : "收藏记录",
                                               tint: clip.isPinned ? .orange : Color.quiet) {
                                        model.togglePin(clip.id)
                                    }
                                    iconButton("eye", clip.displayKind == .link ? "预览网页（空格）" : "快速预览（空格）") {
                                        searchFocused = false
                                        historyInteraction.select(clip)
                                        historyInteraction.preview = clip
                                    }
                                    iconButton("square.stack.3d.up", "放到栈顶") { model.queueClip(clip) }
                                    iconButton("arrow.down.to.line", "粘贴到原光标（⏎）") { paste(clip) }
                                }
                                rowMenu(accessibility: "记录操作") {
                                    Button(clip.displayKind == .link ? "预览网页（空格）" : "完整预览（空格）") {
                                        searchFocused = false
                                        historyInteraction.select(clip)
                                        historyInteraction.preview = clip
                                    }
                                    Button("粘贴到原光标") { paste(clip) }
                                    Divider()
                                    Button("复制") { model.copyClip(clip) }
                                    if [.text, .code, .other].contains(clip.displayKind) {
                                        Button("复制纯文本") { model.copyPlainText(clip) }
                                        Button("合并换行并复制（去 PDF 断行）") { model.copyMergedLines(clip) }
                                    }
                                    Button("放到栈顶") { model.queueClip(clip) }
                                    let splitOptions = model.availableSplitRules(for: clip)
                                    if !splitOptions.isEmpty {
                                        Menu("拆分入粘贴栈") {
                                            ForEach(splitOptions, id: \.rule) { option in
                                                let summary = SplitRule.summaryDelimiters(model.data.customSplitDelimiters)
                                                let title = option.rule == .custom && !summary.isEmpty
                                                    ? "按「\(summary)」拆分（\(option.count) 项）"
                                                    : "\(option.rule.title)（\(option.count) 项）"
                                                Button { model.splitClipIntoStack(clip, rule: option.rule) } label: {
                                                    Label(title, systemImage: option.rule.icon)
                                                }
                                            }
                                        }
                                    }
                                    Divider()
                                    Button(clip.isPinned ? "取消收藏" : "收藏记录") { model.togglePin(clip.id) }
                                    Button("存为常用组件…") { navigation.snippetDraft = model.snippetDraft(from: clip) }
                                    if let address = model.displayAddress(for: clip) {
                                        Button(address.isFileURL ? "在 Finder 中显示" : "在浏览器中打开") { model.openAddress(address) }
                                    }
                                    Divider()
                                    Button("移入回收站", role: .destructive) { model.deleteClip(clip.id) }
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

            footer(left: "\(matches.count) 条记录",
                   keycap: "⇧ / ⌫ / ⌘Z",
                   right: "Shift 多选 · Delete 删除 · ⌘Z 撤销 · 空格预览")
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
                searchField("搜索常用组件名称或类型", text: $snippetSearch)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
            }
            if items.isEmpty {
                empty(model.data.snippets.isEmpty ? "还没有常用组件" : "没有匹配的组件",
                      detail: model.data.snippets.isEmpty
                        ? "保存常填的手机号、开票税号、学号、邮箱或地址；也可在复制历史中右键「存为常用组件」。"
                        : "试试其他关键词。",
                      icon: "square.grid.2x2")
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(items) { item in
                            card(icon: item.kind.icon, iconTint: item.kind.badgeTint,
                                 title: item.name, detail: "\(item.kind.title)  ·  \(item.preview)") {
                                Button("复制") { model.copySnippet(item) }
                                    .controlSize(.small)
                                rowMenu(accessibility: "组件操作") {
                                    Button("编辑组件…") { navigation.snippetDraft = item }
                                    Button("删除组件…", role: .destructive) { confirmSnippet = item }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 16)
                }
            }
            footer(left: "\(model.data.snippets.count) 个组件", keycap: nil, right: "敏感内容在列表中自动遮挡")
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
                searchField("搜索组合名称", text: $compositionSearch)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
            }
            if items.isEmpty {
                empty(model.data.compositions.isEmpty ? "还没有粘贴组合" : "没有匹配的组合",
                      detail: model.data.snippets.isEmpty
                        ? "先在「常用组件」里添加字段，再把它们按填表顺序组合成一键模板。"
                        : "点击右上角「新建组合」，选择组件并拖动手柄排好粘贴顺序。",
                      icon: "rectangle.stack")
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(items) { item in
                            let parts = model.resolved(item)
                            let ready = (1...Composition.limit).contains(parts.count)
                            card(icon: "rectangle.stack.fill", iconTint: accent.primary,
                                 title: item.name,
                                 detail: parts.isEmpty ? "请编辑组合并添加组件" : parts.map(\.name).joined(separator: "  →  ")) {
                                Button(model.data.mode == .stack ? "一键入栈" : "切换并入栈") { model.copyComposition(item) }
                                    .buttonStyle(.borderedProminent)
                                    .tint(accent.buttonFill)
                                    .controlSize(.small)
                                    .disabled(!ready)
                                    .help(model.data.mode == .stack ? "按组合顺序逐项放入栈顶" : "切到栈模式并按组合顺序入栈")
                                rowMenu(accessibility: "组合操作") {
                                    Button("编辑组合…") { editingComposition = item }
                                    Divider()
                                    Button("删除组合", role: .destructive) { model.deleteComposition(item.id) }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 16)
                }
            }
            footer(left: "\(model.data.compositions.count) 个组合", keycap: nil, right: "每组最多 \(Composition.limit) 项 · 菜单栏浮窗也可直接触发")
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
                        Text("定时倾倒：\(model.data.trashAutoEmpty.shortTitle)")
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
                .help("设置回收站自动倾倒时间（默认不自动倾倒）")

                Spacer()

                if model.canUndo {
                    Button { _ = model.undoLastAction() } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text("撤销（⌘Z）")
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
                banner("回收站记录较多，可手动倾倒以释放空间。", action: "倾倒", symbol: "exclamationmark.circle.fill") {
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
                empty("回收站为空", detail: "按 ⌫ 删除的记录和已出栈的便签都会暂存在这里，随时可恢复或按 ⌘Z 撤销。", icon: "trash")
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

                                iconButton("eye", "快速预览（空格）") {
                                    historyInteraction.select(clip)
                                    historyInteraction.preview = clip
                                }
                                Button(isDeleted ? "恢复到历史" : "放回栈顶") {
                                    model.restoreFromTrash(entry.note.id)
                                }
                                .controlSize(.small)
                                iconButton("trash", "彻底删除") {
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
            footer(left: "\(model.data.trash.count) 项 · \(ByteCountFormatter.string(fromByteCount: Int64(model.trashBytes), countStyle: .file))",
                   keycap: "⌫ / ⌘Z",
                   right: "定时倾倒：\(model.data.trashAutoEmpty.shortTitle)")
        }
    }

    private func multiSelectBar(scope: DeleteScope) -> some View {
        let ids = historyInteraction.orderedSelectedIDs()
        return HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 12.5))
                .foregroundStyle(accent.primary)
            Text("已选中 \(ids.count) 项")
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
            Spacer()
            if scope == .history {
                Button("放到栈顶") {
                    model.queueClips(ids)
                    historyInteraction.resetSelection()
                }
                .controlSize(.small)
            } else if scope == .trash {
                Button("恢复选中") {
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
                Label(scope == .trash ? "彻底删除 (⌫)" : "移入回收站 (⌫)", systemImage: "trash")
            }
            .controlSize(.small)
            Button("取消选择") { historyInteraction.resetSelection() }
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
                .accessibilityLabel("清除搜索")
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
            Button(clip.displayKind == .link ? "预览网页（空格）" : "快速预览（空格）") {
                historyInteraction.select(clip)
                historyInteraction.preview = clip
            }
            Button("粘贴到原光标") { paste(clip) }
            Divider()
            Button("复制") { model.copyClip(clip) }
            if [.text, .code, .other].contains(clip.displayKind) {
                Button("复制纯文本") { model.copyPlainText(clip) }
                Button("合并换行并复制（去 PDF 断行）") { model.copyMergedLines(clip) }
            }
            if !model.data.stack.contains(clip.id) {
                Button("放到栈顶") { model.queueClip(clip) }
            }
            let splitOptions = model.availableSplitRules(for: clip)
            if !splitOptions.isEmpty {
                Menu("拆分入粘贴栈") {
                    ForEach(splitOptions, id: \.rule) { option in
                        let summary = SplitRule.summaryDelimiters(model.data.customSplitDelimiters)
                        let title = option.rule == .custom && !summary.isEmpty
                            ? "按「\(summary)」拆分（\(option.count) 项）"
                            : "\(option.rule.title)（\(option.count) 项）"
                        Button { model.splitClipIntoStack(clip, rule: option.rule) } label: {
                            Label(title, systemImage: option.rule.icon)
                        }
                    }
                }
            }
            Divider()
            Button(clip.isPinned ? "取消收藏" : "收藏记录") { model.togglePin(clip.id) }
            Button("存为常用组件…") { navigation.snippetDraft = model.snippetDraft(from: clip) }
            if let address = model.displayAddress(for: clip) {
                Button(address.isFileURL ? "在 Finder 中显示" : "在浏览器中打开") { model.openAddress(address) }
            }
            Divider()
            let targets = historyInteraction.isSelected(clip.id) && historyInteraction.selectedIDs.count > 1
                ? historyInteraction.orderedSelectedIDs()
                : [clip.id]
            if section == .trash {
                Button(targets.count > 1 ? "彻底删除选中的 \(targets.count) 项" : "彻底删除", role: .destructive) {
                    _ = model.permanentlyDeleteFromTrash(targets)
                    historyInteraction.resetSelection()
                }
            } else if section == .stack {
                Button(targets.count > 1 ? "将选中的 \(targets.count) 项移出到回收站" : "移出到回收站", role: .destructive) {
                    _ = model.softDeleteClips(targets, fromStackOnly: true)
                    historyInteraction.resetSelection()
                }
            } else {
                Button(targets.count > 1 ? "将选中的 \(targets.count) 项移入回收站" : "移入回收站", role: .destructive) {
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
            Text(isNew ? "新建常用组件" : "编辑常用组件")
                .font(.system(size: 18, weight: .semibold))
            TextField("组件名称（如：开票税号、收件地址）", text: $draft.name)
                .textFieldStyle(.roundedBorder)
            Picker("类型", selection: $draft.kind) {
                ForEach(ClipboardKind.snippetKinds) { kind in Text(kind.title).tag(kind) }
            }
            if draft.kind.isSensitive {
                HStack {
                    if reveal { TextField("内容", text: $draft.value).textFieldStyle(.roundedBorder) }
                    else { SecureField("内容", text: $draft.value).textFieldStyle(.roundedBorder) }
                    iconButton(reveal ? "eye.slash" : "eye", reveal ? "隐藏内容" : "显示内容") { reveal.toggle() }
                }
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    Text("内容").font(.system(size: 11.5)).foregroundStyle(Color.quiet)
                    TextEditor(text: $draft.value)
                        .font(draft.kind == .code ? .system(size: 12.5, design: .monospaced) : .system(size: 13))
                        .frame(height: 92)
                        .padding(4)
                        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75))
                        .accessibilityLabel("内容")
                }
            }
            if failed { Text("保存失败，请检查本机资料库后重试。").foregroundStyle(.red).font(.system(size: 12)) }
            HStack {
                Spacer()
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("保存") {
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
            Text(isNew ? "新建粘贴组合" : "编辑粘贴组合")
                .font(.system(size: 18, weight: .semibold))
            TextField("组合名称（如：报销开票、简历投递）", text: $draft.name)
                .textFieldStyle(.roundedBorder)
            HStack {
                Text("\(draft.components.count) / \(Composition.limit) 项")
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(Color.quiet)
                Spacer()
                let available = snippets.filter { !draft.components.contains($0.id) }
                Menu("添加组件") {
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
                Text("添加组件后，可拖动手柄调整粘贴顺序。")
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
                                        .accessibilityAction(named: Text("向上移动")) { draft.move(id, by: -1) }
                                        .accessibilityAction(named: Text("向下移动")) { draft.move(id, by: 1) }
                                    iconButton("minus.circle", "移除 \(snippet.name)") {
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
            if failed { Text("保存失败，请检查本机资料库后重试。").foregroundStyle(.red).font(.system(size: 12)) }
            HStack {
                Spacer()
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("保存") {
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
