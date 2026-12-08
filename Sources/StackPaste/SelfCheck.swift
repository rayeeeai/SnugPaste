import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Combine
import CryptoKit
import SwiftUI

@MainActor
enum SelfCheck {
    private static var totalSuites = 0
    private static var totalAssertions = 0
    private static var failures: [String] = []

    static func run() {
        _ = NSApplication.shared
        totalSuites = 0
        totalAssertions = 0
        failures = []

        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }

        runSuite("01. Core Stack (LIFO) & Paste Uses") { testCoreStackAndUses(board: board) }
        runSuite("02. FIFO Queue Order & Drag Reordering") { testFIFOAndReordering(board: board) }
        runSuite("03. Consecutive vs Non-Consecutive Repeated Copies (A-A-B-A-A)") { testRepeatedCopyOrdering(board: board) }
        runSuite("04. Mode Switching, Classic Clipboard Isolation & Concealed Data") { testModeIsolationAndConcealed(board: board) }
        runSuite("05. Split Lines, Paste Formats & PDF Line Cleanup") { testSplitLinesFormatsAndPDF(board: board) }
        runSuite("06. Content Classification (11 Kinds & Code vs Tech-Chat Balance)") { testClassification() }
        runSuite("07. Quick Look Preview Details (Web, Image, File, Sensitive, Code, Color)") { testQuickLookDetails(board: board) }
        runSuite("08. Pinning, Cached Page Title, Snippets & Compositions") { testPinningSnippetsAndCompositions(board: board) }
        runSuite("09. Trash Undo & Safe vs Destructive Empty") { testTrashAndUndo(board: board) }
        runSuite("10. HistoryInteraction: Instant Click, Viewport Isolation & Arrow Navigation") { testHistoryInteractionAndNavigation(board: board) }
        runSuite("11. Desktop Pet Sizing (25%-250%, Mini Preset & Real Panel Resize)") { testDesktopPetSizing(board: board) }
        runSuite("12. Global & Local Keyboard Shortcuts") { testKeyboardShortcuts() }
        runSuite("13. Popover & QuickLook Geometry + Apple Template Menu Icons") { testGeometryAndMenuArtwork() }
        runSuite("14. Encrypted Vault (AES-256-GCM), Migration & Backup/PasteNow Archive") {
            try testVault()
            try testLegacyMigration()
            try testArchiveImportExport(board: board)
            try testLegacyStackConsolidation(board: board)
        }
        runSuite("15. Multi-Delimiter Custom Split & Structural Paragraph/List/Heading Split") {
            testAdvancedSplitting(board: board)
        }
        runSuite("16. Multi-Select (Shift/Cmd/Arrows), Delete to Trash, Cmd+Z Undo & Auto-Empty") {
            try testMultiSelectDeleteUndoAndAutoEmpty(board: board)
        }
        runSuite("17. Multi-Language Localization (zh-Hans/zh-Hant/en/ja/ko) & SnugPaste Rebrand") {
            try testLocalization(board: board)
        }
        runSuite("18. Paste Target Guard (No Cursor Protection & Editable Target Detection)") {
            testPasteTargetGuard(board: board)
        }

        if !failures.isEmpty {
            for message in failures { fputs("FAIL: \(message)\n", stderr) }
            fputs("StackPaste unit tests failed: \(failures.count) failure(s) across \(totalSuites) suites (\(totalAssertions) assertions)\n", stderr)
            exit(1)
        }
        print("All \(totalSuites) unit test suites passed (\(totalAssertions) assertions). StackPaste self-check passed")
    }

    // MARK: - Test Harness Helpers

    private static func runSuite(_ name: String, _ body: () throws -> Void) {
        totalSuites += 1
        let beforeFailures = failures.count
        let beforeAssertions = totalAssertions
        do {
            try body()
        } catch {
            failures.append("[\(name)] Uncaught error: \(error)")
        }
        let ran = totalAssertions - beforeAssertions
        let failed = failures.count - beforeFailures
        if failed == 0 {
            print("[PASS] \(name) (\(ran) assertions)")
        } else {
            print("[FAIL] \(name) (\(failed) failure(s) in \(ran) assertions)")
        }
    }

    private static func expect(_ condition: Bool, _ message: String = "Assertion failed",
                               file: StaticString = #fileID, line: UInt = #line) {
        totalAssertions += 1
        if !condition {
            failures.append("\(file):\(line) — \(message)")
        }
    }

    private static func expectEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String = "",
                                                  file: StaticString = #fileID, line: UInt = #line) {
        totalAssertions += 1
        if actual != expected {
            let note = message.isEmpty ? "" : " (\(message))"
            failures.append("\(file):\(line) — expected \(expected), got \(actual)\(note)")
        }
    }

    private static func copyText(_ string: String, to board: NSPasteboard, model: ClipboardModel, source: String = "测试") {
        expect(ClipboardPayload(text: string).write(to: board), "write text to board")
        model.captureIfChanged(source: source)
    }

    private static func pasteText(_ expected: String, decision: PasteDecision = .prepared,
                                  board: NSPasteboard, model: ClipboardModel) {
        expectEqual(model.preparePaste(source: "测试"), decision, "paste decision")
        expectEqual(board.string(forType: .string), expected, "pasteboard text")
    }

    // MARK: - Suite 01: Core Stack (LIFO) & Paste Uses

    private static func testCoreStackAndUses(board: NSPasteboard) {
        let storage = MemoryStorage()
        let model = ClipboardModel(board: board, preview: true, storage: storage)

        copyText("第一条", to: board, model: model)
        copyText("第二条", to: board, model: model)
        expectEqual(model.stack.map(\.title), ["第二条", "第一条"])

        let secondID = model.stack[0].id
        var draft = model.draft(for: model.stack[0])
        draft.pasteCount = 3
        expect(model.saveDraft(draft), "save repeat count draft")
        expectEqual(model.data.uses(for: secondID), 3)

        model.adjustUses(for: secondID, delta: -1)
        expectEqual(model.data.uses(for: secondID), 2)
        model.adjustUses(for: secondID, delta: 200)
        expectEqual(model.data.uses(for: secondID), WorkspaceData.pasteLimit)
        model.adjustUses(for: secondID, delta: -200)
        expectEqual(model.data.uses(for: secondID), 1)
        model.adjustUses(for: secondID, delta: 1)
        expectEqual(model.data.uses(for: secondID), 2)

        pasteText("第二条", board: board, model: model)
        expectEqual(model.stack.first?.id, secondID)
        expectEqual(model.data.uses(for: secondID), 1)
        expect(model.data.trash.isEmpty, "item should remain in stack until last use")

        pasteText("第二条", board: board, model: model)
        pasteText("第一条", board: board, model: model)
        expect(model.stack.isEmpty, "stack empty after popping all items")
        pasteText("第一条", decision: .blocked, board: board, model: model)
        expectEqual(model.data.trash.count, 2)

        // Stack editor add, edit, stageTopForStandardPaste, removeFromStack, clearStack
        var newDraft = model.draft(for: nil)
        newDraft.text = "手动添加项"
        newDraft.address = "https://example.com/source?token=sample"
        expect(model.saveDraft(newDraft), "save manual stack draft")
        let added = model.stack[0]
        expect(added.matches("example.com/source"), "clip matches URL")
        expectEqual(ClipboardPayload.displayAddress(URL(string: newDraft.address)!), "https://example.com/source")

        var editDraft = model.draft(for: added)
        editDraft.text = "已编辑项"
        expect(model.saveDraft(editDraft), "save edited stack draft")
        expectEqual(model.stack[0].title, "已编辑项")
        expect(model.stageTopForStandardPaste() && board.string(forType: .string) == "已编辑项", "manual stage top")
        expectEqual(model.preparePaste(source: "测试"), .prepared)
        expectEqual(model.preparePaste(source: "测试"), .blocked)

        model.undoPop()
        let restored = model.stack[0]
        model.removeFromStack(restored.id)
        expect(model.stack.isEmpty && model.data.history.contains { $0.id == restored.id })

        copyText("清空测试1", to: board, model: model)
        copyText("清空测试2", to: board, model: model)
        model.clearStack()
        expect(model.stack.isEmpty && !model.history.isEmpty)

        // Disk reload persistence via storage
        model.flushPendingChanges()
        let reloaded = ClipboardModel(board: board, preview: true, storage: storage)
        expectEqual(reloaded.data.history.count, model.data.history.count)
    }

    // MARK: - Suite 02: FIFO Queue Order & Reordering

    private static func testFIFOAndReordering(board: NSPasteboard) {
        let model = ClipboardModel(board: board, preview: true, storage: MemoryStorage())
        model.setStackOrder(.fifo)
        copyText("姓名", to: board, model: model)
        copyText("手机号", to: board, model: model)
        copyText("邮箱", to: board, model: model)
        expectEqual(model.stack.map(\.title), ["姓名", "手机号", "邮箱"], "FIFO preserves reading order")

        // Drag reorder: move "邮箱" to position 0
        let ids = model.stack.map(\.id)
        model.reorderStack(RowReorder.move(ids[2], onto: ids[0], in: ids))
        expectEqual(model.stack.map(\.title), ["邮箱", "姓名", "手机号"], "drag reorder works in FIFO")

        pasteText("邮箱", board: board, model: model)
        pasteText("姓名", board: board, model: model)
        pasteText("手机号", board: board, model: model)
        expect(model.stack.isEmpty)

        // Toggle order back to LIFO
        model.toggleStackOrder()
        expectEqual(model.data.stackOrder, .lifo)
        copyText("一", to: board, model: model)
        copyText("二", to: board, model: model)
        expectEqual(model.stack.map(\.title), ["二", "一"])
    }

    // MARK: - Suite 03: Consecutive vs Non-Consecutive Repeated Copies

    private static func testRepeatedCopyOrdering(board: NSPasteboard) {
        let model = ClipboardModel(board: board, preview: true, storage: MemoryStorage())

        // Classic mode: A, A, B, A -> [A(1), B(1), A(2)]
        model.setMode(.classic)
        copyText("传统A", to: board, model: model)
        copyText("传统A", to: board, model: model)
        copyText("传统B", to: board, model: model)
        copyText("传统A", to: board, model: model)
        expectEqual(model.history.map(\.title), ["传统A", "传统B", "传统A"])
        expectEqual(model.history[0].totalCopies, 1)
        expectEqual(model.history[1].totalCopies, 1)
        expectEqual(model.history[2].totalCopies, 2)
        expect(model.stack.isEmpty)

        // Stack LIFO (.incrementUses): A, A, B, A, A -> [A(x2), B(x1), A(x2)] -> pastes A, A, B, A, A
        model.clearHistory()
        model.setMode(.stack)
        model.setStackOrder(.lifo)
        model.setStackDuplicatePolicy(.incrementUses)
        copyText("A", to: board, model: model)
        copyText("A", to: board, model: model)
        copyText("B", to: board, model: model)
        copyText("A", to: board, model: model)
        copyText("A", to: board, model: model)
        expectEqual(model.stack.map(\.title), ["A", "B", "A"], "LIFO A-A-B-A-A does not pull old A up")
        expectEqual(model.data.uses(for: model.stack[0].id), 2)
        expectEqual(model.data.uses(for: model.stack[1].id), 1)
        expectEqual(model.data.uses(for: model.stack[2].id), 2)
        expectEqual(model.history.map(\.title), ["A", "B", "A"])
        pasteText("A", board: board, model: model)
        pasteText("A", board: board, model: model)
        pasteText("B", board: board, model: model)
        pasteText("A", board: board, model: model)
        pasteText("A", board: board, model: model)
        expect(model.stack.isEmpty)

        // Stack FIFO (.incrementUses): A, A, B, A, A -> [A(x2), B(x1), A(x2)] -> pastes A, A, B, A, A
        model.clearHistory()
        model.setStackOrder(.fifo)
        copyText("A", to: board, model: model)
        copyText("A", to: board, model: model)
        copyText("B", to: board, model: model)
        copyText("A", to: board, model: model)
        copyText("A", to: board, model: model)
        expectEqual(model.stack.map(\.title), ["A", "B", "A"], "FIFO A-A-B-A-A preserves sequence")
        expectEqual(model.data.uses(for: model.stack[0].id), 2)
        expectEqual(model.data.uses(for: model.stack[1].id), 1)
        expectEqual(model.data.uses(for: model.stack[2].id), 2)
        pasteText("A", board: board, model: model)
        pasteText("A", board: board, model: model)
        pasteText("B", board: board, model: model)
        pasteText("A", board: board, model: model)
        pasteText("A", board: board, model: model)
        expect(model.stack.isEmpty)

        // Stack .deduplicate: consecutive double-tap stays x1, non-consecutive A -> B -> A stays separate
        model.clearHistory()
        model.setStackOrder(.lifo)
        model.setStackDuplicatePolicy(.deduplicate)
        copyText("防误触", to: board, model: model)
        copyText("防误触", to: board, model: model)
        copyText("中间项", to: board, model: model)
        copyText("防误触", to: board, model: model)
        expectEqual(model.stack.map(\.title), ["防误触", "中间项", "防误触"])
        expectEqual(model.data.uses(for: model.stack[0].id), 1)
        expectEqual(model.data.uses(for: model.stack[2].id), 1)

        // Stack .appendNew: even consecutive repeats append distinct entries
        model.clearHistory()
        model.setStackDuplicatePolicy(.appendNew)
        copyText("独立项", to: board, model: model)
        copyText("独立项", to: board, model: model)
        expectEqual(model.stack.map(\.title), ["独立项", "独立项"])
        expectEqual(model.history.count, 1, "history still cleanly merged for consecutive appendNew")

        // UndoPop on A -> B -> A must restore popped A on top without pulling deeper A
        model.clearHistory()
        model.setStackDuplicatePolicy(.incrementUses)
        copyText("A", to: board, model: model)
        copyText("B", to: board, model: model)
        copyText("A", to: board, model: model)
        pasteText("A", board: board, model: model)
        expectEqual(model.stack.map(\.title), ["B", "A"])
        model.undoPop()
        expectEqual(model.stack.map(\.title), ["A", "B", "A"], "undoPop restores A above B")
    }

    // MARK: - Suite 04: Mode Switching, Isolation & Protected Data

    private static func testModeIsolationAndConcealed(board: NSPasteboard) {
        let model = ClipboardModel(board: board, preview: true, storage: MemoryStorage())

        // Classic clipboard snapshot isolation (.isolate default)
        model.setMode(.classic)
        copyText("传统模式原内容", to: board, model: model)
        model.setMode(.stack)
        copyText("栈临时1", to: board, model: model)
        copyText("栈临时2", to: board, model: model)
        pasteText("栈临时2", board: board, model: model)
        model.setMode(.classic)
        expectEqual(board.string(forType: .string), "传统模式原内容", "switching back to classic restores classic snapshot")
        expectEqual(model.stack.map(\.title), ["栈临时1"], "parked stack stays intact")

        // .keepLatest policy keeps latest copy on switch back
        model.setModeSwitchPolicy(.keepLatest)
        model.setMode(.stack)
        copyText("栈最新内容", to: board, model: model)
        pasteText("栈最新内容", board: board, model: model)
        model.setMode(.classic)
        expectEqual(board.string(forType: .string), "栈最新内容", "keepLatest preserves latest copy")
        model.setModeSwitchPolicy(.isolate)

        // Unpolled copy before mode switch belongs to the mode active when copied
        let parked = model.data.stack
        let unpolled = ClipboardPayload(text: "切模式前刚复制")
        expect(unpolled.write(to: board))
        model.setMode(.stack)
        expectEqual(model.data.stack, parked, "unpolled classic copy does not enter stack")
        model.setMode(.classic)
        expectEqual(board.string(forType: .string), "切模式前刚复制")

        // Concealed pasteboard (password managers) must be bypassed cleanly
        model.setMode(.stack)
        let privateItem = NSPasteboardItem()
        privateItem.setString("SuperSecretPassword", forType: .string)
        privateItem.setData(Data(), forType: .init("org.nspasteboard.ConcealedType"))
        board.clearContents()
        expect(board.writeObjects([privateItem]))
        let historyBefore = model.history.count
        pasteText("SuperSecretPassword", decision: .system, board: board, model: model)
        expectEqual(model.history.count, historyBefore, "concealed data never saved to history")

        // Auto-return flag toggles cleanly
        model.setAutoReturnToClassic(true)
        expect(model.data.autoReturnToClassicWhenEmpty)
        model.setAutoReturnToClassic(false)
        expect(!model.data.autoReturnToClassicWhenEmpty)

        // Feedback stream fires accurate copy / paste events
        var feedback: [ClipboardFeedback] = []
        let sub = model.clipboardFeedback.sink { feedback.append($0) }
        defer { sub.cancel() }
        model.clearStack()
        copyText("反馈测试", to: board, model: model)
        let clip = model.stack[0]
        model.adjustUses(for: clip.id, delta: 1)
        pasteText("反馈测试", board: board, model: model)
        pasteText("反馈测试", board: board, model: model)
        model.copyClip(clip)
        expectEqual(feedback, [.copy, .paste, .paste, .copy])
    }

    // MARK: - Suite 05: Split Lines, Paste Formats & PDF Line Cleanup

    private static func testSplitLinesFormatsAndPDF(board: NSPasteboard) {
        let model = ClipboardModel(board: board, preview: true, storage: MemoryStorage())

        // Default splitLines is OFF for fresh installs so multi-line paragraphs stay intact
        expect(!model.data.splitLines)
        let block = "第一行\r\n\r\n第二行\n第三行\n"
        copyText(block, to: board, model: model)
        expectEqual(model.stack.count, 1)
        let multiClip = model.stack[0]
        expect(model.canSplitLines(multiClip))
        pasteText(block, board: board, model: model)

        // On-demand split while auto splitLines is OFF
        model.splitClipIntoStack(multiClip)
        expectEqual(model.stack.map(\.title), ["第一行", "第二行", "第三行"])
        pasteText("第一行", board: board, model: model)
        pasteText("第二行", board: board, model: model)
        pasteText("第三行", board: board, model: model)

        // Auto splitLines ON
        model.setSplitLines(true)
        let richList = ClipboardPayload(items: [[
            .init(type: NSPasteboard.PasteboardType.string.rawValue, data: Data("第一项\n第二项".utf8)),
            .init(type: NSPasteboard.PasteboardType.html.rawValue, data: Data("<ul><li>第一项</li><li>第二项</li></ul>".utf8))
        ]])
        expect(richList.write(to: board))
        model.captureIfChanged(source: "测试")
        let root = model.history[0]
        expectEqual(model.stack.count, 2)
        for line in ["第一项", "第二项"] {
            expectEqual(model.preparePaste(source: "测试"), .prepared)
            expectEqual(board.string(forType: .string), line)
            expect(board.data(forType: .html) == nil, "split lines paste as plain text")
        }

        // Plain vs Formatted paste style
        model.setSplitLines(false)
        model.queueClip(root)
        expectEqual(model.preparePaste(source: "测试"), .prepared)
        expect(board.data(forType: .html) == nil, "plain style strips HTML")
        model.setPasteTextStyle(.formatted)
        model.queueClip(root)
        expectEqual(model.preparePaste(source: "测试"), .prepared)
        expect(board.data(forType: .html) != nil, "formatted style keeps HTML")

        // Explicit copyPlainText & copyMergedLines (PDF line-break cleanup)
        model.copyPlainText(root)
        expectEqual(board.string(forType: .string), "第一项\n第二项")
        expect(board.data(forType: .html) == nil)

        expectEqual(ClipboardKind.mergeHardLineBreaks("这是第一行\n这是第二行\n\nHello\nworld-\ning"),
                    "这是第一行这是第二行\n\nHello worlding", "PDF CJK + English hyphen line merger")
        model.copyMergedLines(root)
        expectEqual(board.string(forType: .string), "第一项第二项")

        // Paragraph splitting preserves internal line breaks and splits on blank lines
        let article = "第一段第一行\n第一段第二行\n\n第二段内容\n   \n第三段内容"
        expectEqual(SplitRule.paragraph.split(article), ["第一段第一行\n第一段第二行", "第二段内容", "第三段内容"])

        // Sentence splitting: Chinese + closing quotes + stacked punctuation + English decimals/URLs/abbreviations
        expectEqual(SplitRule.sentence.split("你好！今天天气真好。去散步吗？"), ["你好！", "今天天气真好。", "去散步吗？"])
        expectEqual(SplitRule.sentence.split("他说：“太棒了！”然后笑着离开。"), ["他说：“太棒了！”", "然后笑着离开。"])
        expectEqual(SplitRule.sentence.split("真的吗？！太好了！"), ["真的吗？！", "太好了！"])
        expectEqual(
            SplitRule.sentence.split("Dr. Smith published v2.0 at https://example.com?a=1. It improved accuracy by 3.14%! Really?"),
            ["Dr. Smith published v2.0 at https://example.com?a=1.", "It improved accuracy by 3.14%!", "Really?"],
            "English sentence split skips Dr., v2.0, URL ?a=1, 3.14%"
        )
        expectEqual(
            SplitRule.sentence.split("Fig. 1 shows the result (see Smith et al. 2024). Next, we evaluate latency."),
            ["Fig. 1 shows the result (see Smith et al. 2024).", "Next, we evaluate latency."],
            "Academic citations Fig. and et al. do not falsely split"
        )

        // Tab splitting (Excel / spreadsheet rows)
        expectEqual(SplitRule.tab.split("张三\t13800001234\talice@co.com\n李四\t研发部"),
                    ["张三", "13800001234", "alice@co.com", "李四", "研发部"])

        // Custom delimiter splitting (Chinese enumeration comma, pipe, multi-char ---, escaped \t)
        expectEqual(SplitRule.custom.split("苹果、香蕉、橘子", customDelimiter: "、"), ["苹果", "香蕉", "橘子"])
        expectEqual(SplitRule.custom.split("A | B | C", customDelimiter: "|"), ["A", "B", "C"])
        expectEqual(SplitRule.custom.split("Part 1---Part 2---Part 3", customDelimiter: "---"), ["Part 1", "Part 2", "Part 3"])
        expectEqual(SplitRule.custom.split("甲\t乙\t丙", customDelimiter: "\\t"), ["甲", "乙", "丙"])

        // Live auto-split by sentence in Stack mode
        model.clearHistory()
        model.setSplitRule(.sentence)
        copyText("第一句。第二句！第三句？", to: board, model: model)
        expectEqual(model.stack.map(\.title), ["第一句。", "第二句！", "第三句？"])
        pasteText("第一句。", board: board, model: model)
        pasteText("第二句！", board: board, model: model)
        pasteText("第三句？", board: board, model: model)

        // Auto-split safety cap (> 100 items stays intact as whole clip)
        model.setSplitRule(.line)
        let giantLog = (1...120).map { "line \($0)" }.joined(separator: "\n")
        copyText(giantLog, to: board, model: model)
        expectEqual(model.stack.count, 1, "over-limit auto-split falls back safely to whole clip")

        // On-demand multi-rule split while auto-split is OFF
        model.clearHistory()
        model.setSplitRule(.off)
        model.setCustomSplitDelimiter("、")
        copyText("苹果、香蕉、橘子", to: board, model: model)
        let listClip = model.history[0]
        let available = model.availableSplitRules(for: listClip)
        expect(available.contains(where: { $0.rule == .custom && $0.count == 3 }), "availableSplitRules reports custom count")
        model.splitClipIntoStack(listClip, rule: .custom)
        expectEqual(model.stack.prefix(3).map(\.title), ["苹果", "香蕉", "橘子"])
    }

    // MARK: - Suite 06: Smart Content Classification

    private static func testClassification() {
        // Core non-code types
        expectEqual(ClipboardKind.classify("11010519491231002X"), .identity)
        expectEqual(ClipboardKind.classify("138 0000 1234"), .phone)
        expectEqual(ClipboardKind.classify("4111-1111-1111-1111"), .bank)
        expectEqual(ClipboardKind.classify("www.example.com"), .link)
        expectEqual(ClipboardKind.classify("https://developer.apple.com/"), .link)
        expectEqual(ClipboardKind.classify("alice@university.edu.cn"), .email)
        expectEqual(ClipboardKind.classify("#D4652A"), .color)
        expectEqual(ClipboardKind.classify("#F80"), .color)
        expectEqual(ClipboardKind.classify("rgb(212, 101, 42)"), .color)
        expectEqual(ClipboardKind.classify("rgba(212, 101, 42, 0.5)"), .color)
        expect(ClipboardKind.parsedColor("#D4652A") != nil)
        expect(ClipboardKind.parsedColor("rgb(300, 0, 0)") == nil, "out-of-range RGB rejected")

        // Real code & CLI commands
        let codeSamples = [
            "git clone",
            "git clone https://github.com/apple/swift.git",
            #"git commit -m "修复标题栏问题""#,
            "cd ~/Documents/项目文件夹",
            "go test ./...",
            "make clean",
            #"print("你好世界")"#,
            "for i in range(10):\n    print(i)",
            "int a = 1;\nint b = 2;\nprintf(\"%d\\n\", a + b);",
            "#include <stdio.h>",
            #"const user = { name: "Alice", age: 28 };"#,
            "select id, name from users where active = 1",
            ".card {\n  display: flex;\n  padding: 12px;\n}",
            #"<div class="hero"><span>Hello</span></div>"#,
            "df.groupby('city')['sales'].mean()",
            "ls -la /tmp",
            "```python\nx = 1\n```",
            #"{"key": "value"}"#,
            #"\begin{equation} E = mc^2 \end{equation}"#
        ]
        for sample in codeSamples {
            expectEqual(ClipboardKind.classify(sample), .code, "should classify as code: \(sample)")
        }

        // Mixed Chinese/English tech chat & plain prose MUST stay .text
        let proseSamples = [
            "git clone一下这些内容",
            "git pull 一下最新代码",
            "python 跑不起来了帮我看下",
            "docker 镜像构建太慢怎么办",
            "import 一下这个库",
            "const 是常量声明",
            "make sure to send the report",
            "go to the meeting",
            "find out what happened",
            "git is a version control tool",
            "周五 10:00 · Q4 设计评审会议纪要\n请提前确认原型交互细节",
            "if you have time tomorrow, let me know.\nreturn the book to the library."
        ]
        for sample in proseSamples {
            expectEqual(ClipboardKind.classify(sample), .text, "should stay plain text: \(sample)")
        }

        // Image / file payload detection + WebArchive source URL extraction
        let pngURL = URL(fileURLWithPath: "/tmp/sample.png")
        let imgRef = ClipboardPayload(file: pngURL)
        expectEqual(imgRef.detectedKind, .image)
        expectEqual(imgRef.sourceAddress, pngURL)

        let multiFiles = ClipboardPayload(items: [
            [.init(type: NSPasteboard.PasteboardType.fileURL.rawValue, data: Data("file:///tmp/first.txt".utf8))],
            [.init(type: NSPasteboard.PasteboardType.fileURL.rawValue, data: Data("file:///tmp/second.txt".utf8))]
        ])
        expectEqual(multiFiles.detectedKind, .file)

        let archive = ["WebMainResource": ["WebResourceURL": "https://example.com/actual-source"]]
        let archiveData = try! PropertyListSerialization.data(fromPropertyList: archive, format: .binary, options: 0)
        let richItem = ClipboardPayload(items: [[.init(type: "com.apple.webarchive", data: archiveData)]])
        expectEqual(richItem.sourceAddress?.absoluteString, "https://example.com/actual-source")
    }

    // MARK: - Suite 07: Quick Look Preview Details

    private static func testQuickLookDetails(board: NSPasteboard) {
        let model = ClipboardModel(board: board, preview: true, storage: MemoryStorage())

        func resolvePreview(_ clip: Clip) -> ClipDetail {
            let sem = DispatchSemaphore(value: 0)
            var output: ClipDetail = .unavailable
            // loadPreview dispatches completion on main queue; pump run loop briefly.
            var done = false
            model.loadPreview(clip) { detail in
                output = detail
                done = true
                sem.signal()
            }
            let deadline = Date().addingTimeInterval(2.0)
            while !done && Date() < deadline {
                RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
            }
            expect(done, "loadPreview completed within timeout")
            return output
        }

        // Link -> .web(url, rawText:)
        copyText("https://developer.apple.com/design", to: board, model: model)
        if case let .web(url, raw) = resolvePreview(model.history[0]) {
            expectEqual(url.host, "developer.apple.com")
            expectEqual(raw, "https://developer.apple.com/design")
        } else {
            expect(false, "link clip should preview as .web")
        }

        // Sensitive phone -> .sensitive(masked, raw, .phone)
        copyText("138 0000 1234", to: board, model: model)
        if case let .sensitive(masked, raw, kind) = resolvePreview(model.history[0]) {
            expectEqual(masked, "••••  1234")
            expectEqual(raw, "138 0000 1234")
            expectEqual(kind, .phone)
        } else {
            expect(false, "phone clip should preview as .sensitive")
        }

        // Color -> .text with non-nil colorSwatch
        copyText("#D4652A", to: board, model: model)
        if case let .text(text, isCode, swatch) = resolvePreview(model.history[0]) {
            expectEqual(text, "#D4652A")
            expect(!isCode)
            expect(swatch != nil, "color preview includes swatch")
        } else {
            expect(false, "color clip should preview as .text with swatch")
        }

        // Code -> .text with isCode == true
        copyText("git status --short", to: board, model: model)
        if case let .text(_, isCode, _) = resolvePreview(model.history[0]) {
            expect(isCode, "code preview enables monospace flag")
        } else {
            expect(false, "code clip should preview as .text(isCode: true)")
        }

        // Files -> .files([URL])
        let filePayload = ClipboardPayload(file: URL(fileURLWithPath: "/tmp/notes.pdf"))
        expect(filePayload.write(to: board))
        model.captureIfChanged(source: "Finder")
        if case let .files(urls) = resolvePreview(model.history[0]) {
            expectEqual(urls.first?.lastPathComponent, "notes.pdf")
        } else {
            expect(false, "file clip should preview as .files")
        }

        // Image -> .image(image, pixelSize)
        if let icon = NSImage(systemSymbolName: "photo", accessibilityDescription: nil),
           let tiff = icon.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            let imgPayload = ClipboardPayload(items: [[.init(type: NSPasteboard.PasteboardType.png.rawValue, data: png)]])
            expect(imgPayload.write(to: board))
            model.captureIfChanged(source: "Finder")
            if case let .image(_, size) = resolvePreview(model.history[0]) {
                expect(size != nil && (size?.width ?? 0) > 0, "image preview resolves pixel dimensions")
            } else {
                expect(false, "image clip should preview as .image")
            }
        }
    }

    // MARK: - Suite 08: Pinning, Cached Page Title, Snippets & Compositions

    private static func testPinningSnippetsAndCompositions(board: NSPasteboard) {
        let model = ClipboardModel(board: board, preview: true, storage: MemoryStorage())

        copyText("https://developer.apple.com/", to: board, model: model)
        let linkClip = model.history[0]
        model.togglePin(linkClip.id)
        expectEqual(model.record(linkClip.id)?.isPinned, true)
        model.cachePageTitle("Apple Developer", for: linkClip.id)
        expectEqual(model.record(linkClip.id)?.pageTitle, "Apple Developer")
        expectEqual(model.record(linkClip.id)?.matches("Apple Developer"), true)

        // Consecutive repeat preserves pin & cached page title
        copyText("https://developer.apple.com/", to: board, model: model)
        expectEqual(model.history[0].isPinned, true)
        expectEqual(model.history[0].pageTitle, "Apple Developer")
        expectEqual(model.history[0].totalCopies, 2)

        // Convert clip to snippet draft
        let derived = model.snippetDraft(from: model.history[0])
        expectEqual(derived.name, "Apple Developer")
        expectEqual(derived.kind, .link)

        // Snippets & Compositions
        let first = Snippet(name: "字段一", value: "数据1")
        let second = Snippet(name: "字段二", kind: .phone, value: "13800001234")
        let third = Snippet(name: "字段三", value: "数据3")
        expect(second.preview == "••••  1234", "sensitive snippet masks preview")
        expect(model.saveSnippet(first) && model.saveSnippet(second) && model.saveSnippet(third))

        var comp = Composition(name: "报销模板", components: [second.id, first.id, third.id])
        comp.move(first.id, by: -1)
        expect(model.saveComposition(comp))
        expect(!model.saveComposition(Composition(name: "超限", components: Array(repeating: first.id, count: Composition.limit + 1))),
               "composition enforces 20-item limit")

        model.setMode(.classic)
        model.copyComposition(comp)
        expectEqual(model.data.mode, .stack)
        expectEqual(model.stack.prefix(3).map(\.title), ["字段一", "字段二", "字段三"])
        expectEqual(board.string(forType: .string), "数据1")

        // Paste composition interrupted by temporary copy (tests immediate capture inside preparePaste)
        let target = NSTextView(frame: .zero)
        pasteText("数据1", board: board, model: model)
        expect(target.readSelection(from: board))
        expect(ClipboardPayload(text: "临时插入").write(to: board))
        pasteText("临时插入", board: board, model: model)
        expect(target.readSelection(from: board))
        pasteText("13800001234", board: board, model: model)
        expect(target.readSelection(from: board))
        pasteText("数据3", board: board, model: model)
        expect(target.readSelection(from: board))
        expectEqual(target.string, "数据1临时插入13800001234数据3")

        // Deleting a snippet cascades cleanly from compositions
        model.deleteSnippet(second.id)
        expectEqual(model.data.compositions.first?.components, [first.id, third.id])
    }

    // MARK: - Suite 09: Trash Undo & Safe vs Destructive Empty

    private static func testTrashAndUndo(board: NSPasteboard) {
        let storage = MemoryStorage()
        let model = ClipboardModel(board: board, preview: true, storage: storage)

        copyText("便签1", to: board, model: model)
        copyText("便签2", to: board, model: model)
        let id2 = model.stack[0].id
        pasteText("便签2", board: board, model: model)
        expectEqual(model.data.trash.map(\.id), [id2])

        // Undo puts it right back on top
        model.undoPop()
        expectEqual(model.stack.first?.id, id2)
        expect(model.data.trash.isEmpty)

        // Pop again and test SAFE emptyTrash (preserves main copy history!)
        pasteText("便签2", board: board, model: model)
        model.emptyTrash(deleteFromHistory: false)
        expect(model.data.trash.isEmpty)
        expect(model.history.contains { $0.id == id2 }, "safe emptyTrash keeps copy history intact")
        expect((try? storage.payload(id2)) != nil, "safe emptyTrash preserves payload for history")

        // Re-queue, pop, and test DESTRUCTIVE emptyTrash (purges history & payload!)
        model.queueClip(model.record(id2)!)
        pasteText("便签2", board: board, model: model)
        let survivingStack = model.data.stack
        model.emptyTrash(deleteFromHistory: true)
        expect(model.data.trash.isEmpty)
        expect(!model.history.contains { $0.id == id2 }, "destructive emptyTrash deletes from history")
        expect((try? storage.payload(id2)) == nil, "destructive emptyTrash removes payload from storage")
        expectEqual(model.data.stack, survivingStack)
    }

    // MARK: - Suite 10: HistoryInteraction, Instant Click, Viewport Isolation & Arrow Navigation

    private static func testHistoryInteractionAndNavigation(board: NSPasteboard) {
        let model = ClipboardModel(board: board, preview: true, storage: MemoryStorage())
        for i in 1...15 { copyText("条目 \(i)", to: board, model: model) }
        let clips = model.history
        expectEqual(clips.count, 15)

        let interaction = HistoryInteraction()
        let stackViewport = UUID()
        let historyViewport = UUID()

        // Regression test for Bug #2: switching tabs must NOT wipe newly attached viewport's items
        interaction.attachViewport(stackViewport, items: clips.prefix(5).map(\.id))
        interaction.attachViewport(historyViewport, items: clips.map(\.id))
        // Old tab's onDisappear fires AFTER new tab's onAppear!
        interaction.detachViewport(stackViewport)
        expectEqual(interaction.activeViewportID, historyViewport, "active viewport owner preserved")
        expectEqual(interaction.items.count, 15, "old viewport detach did NOT wipe new tab's items!")

        // Only first 4 items fit in viewport
        var frames: [UUID: CGRect] = [:]
        for idx in 0..<4 {
            frames[clips[idx].id] = CGRect(x: 0, y: CGFloat(idx * 50), width: 320, height: 48)
        }
        // 5th item is partially clipped at bottom
        frames[clips[4].id] = CGRect(x: 0, y: 200, width: 320, height: 48)
        interaction.sync(frames: frames, viewportHeight: 220, items: clips.map(\.id), viewportID: historyViewport)

        // Cmd+1..9 resolves visible viewport indices
        let cmd2 = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0,
            windowNumber: 0, context: nil, characters: "2", charactersIgnoringModifiers: "2", isARepeat: false, keyCode: 19)!
        expectEqual(interaction.clipID(for: cmd2), clips[1].id)
        expect(interaction.number(for: clips[1].id) == nil, "badge hidden when Cmd up")
        interaction.commandDown = true
        expectEqual(interaction.number(for: clips[1].id), 2)

        // Regression test for Bug #3: 0ms instant single click + double-click tracking
        expect(!interaction.handleTap(on: clips[0], now: 10.0, interval: 0.4), "first tap selects immediately (not double)")
        expectEqual(interaction.selected?.id, clips[0].id, "selected updates immediately on tap 1")
        expect(interaction.handleTap(on: clips[0], now: 10.2, interval: 0.4), "second rapid tap triggers double-click")
        expect(!interaction.handleTap(on: clips[0], now: 10.3, interval: 0.4), "triple tap resets and starts fresh")
        expect(!interaction.handleTap(on: clips[1], now: 10.35, interval: 0.4), "tapping different clip never counts as double")
        expectEqual(interaction.selected?.id, clips[1].id, "selection highlight moves cleanly to clicked item")

        // Arrow navigation walks past viewport fold (item 4 -> item 5 -> ... -> item 15) & live-updates preview
        interaction.select(clips[3])
        interaction.preview = clips[3]
        let tickBefore = interaction.navigationTick
        expect(interaction.navigate(by: 1, resolve: { model.record($0) }), "down arrow steps onto clipped/offscreen #5")
        expectEqual(interaction.selected?.id, clips[4].id)
        expectEqual(interaction.preview?.id, clips[4].id, "Quick Look preview live-follows arrow key")
        expectEqual(interaction.scrollTarget?.id, clips[4].id, "scrollTarget triggers for non-fully-visible item")
        expectEqual(interaction.scrollTarget?.direction, 1)
        expect(interaction.navigationTick > tickBefore, "navigationTick increments to clear stale hover")

        for _ in 5..<15 {
            expect(interaction.navigate(by: 1, resolve: { model.record($0) }))
        }
        expectEqual(interaction.selected?.id, clips[14].id, "navigates all the way to item #15 beyond 9-item cap")
        expect(interaction.navigate(by: -1, resolve: { model.record($0) }))
        expectEqual(interaction.selected?.id, clips[13].id)
        expectEqual(interaction.scrollTarget?.direction, -1)

        // resetSelection preserves items so arrow keys keep working after filter/tab reset
        interaction.resetSelection()
        expect(interaction.selected == nil && interaction.preview == nil)
        expectEqual(interaction.items.count, 15, "resetSelection preserves viewport items")
        expect(interaction.navigate(by: 1, resolve: { model.record($0) }), "arrow down selects first item from nil")
        expectEqual(interaction.selected?.id, clips[0].id)
    }

    // MARK: - Suite 11: Desktop Pet Sizing (Regression for Mini 35% Bug)

    private static func testDesktopPetSizing(board: NSPasteboard) {
        let model = ClipboardModel(board: board, preview: true, storage: MemoryStorage())

        // Clamping & precision bounds
        model.setPetScale(6)
        expectEqual(model.petScale, 2.50)
        model.setPetScale(0.02)
        expectEqual(model.petScale, 0.25)
        model.setPetScale(.nan)
        expectEqual(model.petScale, 1.0)

        // All 5 presets (especially 迷你 0.35!) preserve exact values and monotonic artwork sizes
        let presets: [Double] = [0.25, 0.35, 0.60, 1.0, 1.60, 2.20, 2.50]
        var prevWidth: CGFloat = 0
        for scale in presets {
            model.setPetScale(scale)
            expectEqual(model.petScale, scale, "preset \(scale) must not snap away")
            let art = PetSize.artwork(scale: scale)
            let panelSize = PetSize.panel(scale: scale)
            expect(art.width > prevWidth, "artwork width increases monotonically at \(scale)")
            expect(panelSize.width >= PetSize.controlsSize.width, "panel width accommodates controls at \(scale)")
            expect(panelSize.height >= art.height + PetSize.controlsSize.height, "panel height fits artwork + controls")
            prevWidth = art.width
        }

        // Real NSPanel shrink test: 2.20 -> 1.0 -> 0.35 (迷你) -> 0.25 with sizingOptions = []
        let initialSize = PetSize.panel(scale: 2.20)
        let panel = NSPanel(contentRect: NSRect(x: 200, y: 200, width: initialSize.width, height: initialSize.height),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.minSize = NSSize(width: 40, height: 40)
        panel.contentMinSize = NSSize(width: 40, height: 40)
        let host = NSHostingView(rootView: Text("Pet").frame(width: initialSize.width, height: initialSize.height))
        host.sizingOptions = []
        panel.contentView = host

        for targetScale in [1.0, 0.35, 0.25, 1.60] {
            let targetSize = PetSize.panel(scale: targetScale)
            let frame = PetSize.fit(CGRect(origin: panel.frame.origin, size: targetSize),
                                    in: CGRect(x: 0, y: 0, width: 1440, height: 900))
            panel.setFrame(frame, display: false)
            expectEqual(panel.frame.size, targetSize, "real NSPanel resizes cleanly to \(targetScale)")
        }

        // PetPlacement levels & motion preferences persistence
        model.setPetPlacement(.desktop)
        expect(model.displayPreferences.petPlacement.level.rawValue < NSWindow.Level.normal.rawValue)
        for activity in PetActivity.allCases { model.togglePetActivity(activity) }
        model.togglePetActivity(.tea)
        model.setPetMotionInterval(35)
        let encoded = try! JSONEncoder().encode(model.displayPreferences)
        let restored = try! JSONDecoder().decode(DisplayPreferences.self, from: encoded)
        expectEqual(restored.petMotion.activities, [.tea])
        expectEqual(restored.petMotion.interval, 35)
    }

    // MARK: - Suite 12: Keyboard Shortcuts

    private static func testKeyboardShortcuts() {
        let cmdV = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true)!
        cmdV.flags = .maskCommand
        expectEqual(PasteKeyboard.commandKey(cmdV), "v")
        cmdV.flags = [.maskCommand, .maskShift]
        expect(PasteKeyboard.commandKey(cmdV) == nil)

        var prefs = DisplayPreferences()
        let popEvent = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true)!
        popEvent.flags = [.maskControl, .maskAlternate]
        expectEqual(PasteKeyboard.globalAction(for: popEvent, preferences: prefs), .togglePopover)

        let modeEvent = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_S), keyDown: true)!
        modeEvent.flags = [.maskControl, .maskAlternate]
        expectEqual(PasteKeyboard.globalAction(for: modeEvent, preferences: prefs), .toggleMode)

        let undoEvent = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_Z), keyDown: true)!
        undoEvent.flags = [.maskControl, .maskAlternate]
        expectEqual(PasteKeyboard.globalAction(for: undoEvent, preferences: prefs), .undoPop)

        prefs.popoverShortcut = .shiftCmdV
        popEvent.flags = [.maskShift, .maskCommand]
        expectEqual(PasteKeyboard.globalAction(for: popEvent, preferences: prefs), .togglePopover)

        prefs.globalShortcutsEnabled = false
        expect(PasteKeyboard.globalAction(for: popEvent, preferences: prefs) == nil)
        expect(PasteKeyboard.globalAction(for: modeEvent, preferences: prefs) == nil)
        expect(PasteKeyboard.globalAction(for: undoEvent, preferences: prefs) == nil)
    }

    // MARK: - Suite 13: Popover & QuickLook Geometry + Menu Bar Artwork

    private static func testGeometryAndMenuArtwork() {
        let screen = CGRect(x: -900, y: 65, width: 900, height: 699)
        let anchor = CGRect(x: -40, y: 764, width: 19, height: 22)
        let frame = StatusPanel.placement(anchor: anchor, screen: screen)
        expectEqual(frame.maxY, 760)
        expectEqual(frame.height, 608)
        expect(frame.maxX <= screen.maxX - 6)

        let smallScreen = CGRect(x: 0, y: 80, width: 320, height: 472)
        let smallAnchor = CGRect(x: 12, y: 552, width: 20, height: 24)
        let small = StatusPanel.placement(anchor: smallAnchor, screen: smallScreen)
        expect(smallScreen.contains(small) && small.maxY == 548)
        expect(StatusPanel.placement(anchor: .zero, screen: screen).isEmpty)

        let centeredAnchor = CGRect(x: -486, y: 764, width: 20, height: 24)
        expectEqual(StatusPanel.placement(anchor: centeredAnchor, screen: screen).midX, centeredAnchor.midX)
        expect(StatusPanel.placement(anchor: centeredAnchor.offsetBy(dx: 901, dy: 0), screen: screen).isEmpty)

        // Side-docked Quick Look placement (docks left when popover is on right, docks right when popover is on left)
        let linkClip = Clip(payload: ClipboardPayload(text: "https://apple.com"), source: "Safari")
        let qlLeft = QuickLookPanel.placement(beside: frame, screen: screen, for: linkClip)
        expect(qlLeft.width >= 320 && qlLeft.maxX <= frame.minX && screen.contains(qlLeft))

        let leftAnchorPanel = CGRect(x: 10, y: 200, width: 378, height: 600)
        let wideScreen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let qlRight = QuickLookPanel.placement(beside: leftAnchorPanel, screen: wideScreen, for: linkClip)
        expect(qlRight.minX >= leftAnchorPanel.maxX && wideScreen.contains(qlRight))

        // Menu bar icons: all 5 customizable styles render crisp Apple template images; default is .sheepOutline (方案 1)
        expectEqual(DisplayPreferences().menuBarIconStyle, .sheepOutline, "default menu bar icon style is scheme 1 (sheepOutline)")
        expectEqual(MenuBarIconStyle.allCases.count, 5, "all 5 menu bar icon styles available")
        for style in MenuBarIconStyle.allCases {
            for mode in PasteMode.allCases {
                let statusImg = MenuArtwork.image(mode, style: style)
                let tiltedImg = MenuArtwork.image(mode, style: style, clockwise: 12)
                expect(statusImg.isTemplate, "status icon must be template for \(style.rawValue)/\(mode.rawValue)")
                expect(tiltedImg.isTemplate, "animated status icon must be template for \(style.rawValue)/\(mode.rawValue)")
                expect(statusImg.size.width > 0 && statusImg.size.height > 0)
                expect(statusImg.tiffRepresentation != nil && tiltedImg.tiffRepresentation != nil)
            }
        }
        // Verify bundled MenuIcons assets exist inside .app bundle
        for resource in ["SheepStackOutline", "SheepClassicOutline", "SheepStackSolid", "SheepStackEmblem", "SheepClassicEmblem"] {
            expect(Bundle.main.url(forResource: resource, withExtension: "png", subdirectory: "MenuIcons") != nil,
                   "bundled MenuIcons/\(resource).png must exist")
        }
        for mode in PasteMode.allCases {
            let emblemImg = MenuArtwork.emblem(mode)
            expect(!emblemImg.isTemplate, "in-app emblem must preserve colors")
            expect(emblemImg.tiffRepresentation != nil)
        }
    }

    // MARK: - Suite 14: Vault, Migration & Archive

    private static func testVault() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let key = SymmetricKey(size: .bits256)
        let vault = try Vault(root: directory, key: key)
        let value = "Local encryption self-check"
        let payload = ClipboardPayload(text: value)
        let clip = Clip(payload: payload, source: "测试")
        var state = WorkspaceData()
        state.history = [clip]
        state.stack = [clip.id]
        try vault.savePayload(payload, id: clip.id)
        try vault.save(state)
        let encrypted = try Data(contentsOf: directory.appendingPathComponent("Library.vault"))
        expect(encrypted.range(of: Data(value.utf8)) == nil, "vault file must not contain plaintext")
        let reloaded = try Vault(root: directory, key: key)
        expectEqual(try reloaded.load().stack, [clip.id])
        expectEqual(try reloaded.payload(clip.id), payload)
        let wrongKey = try Vault(root: directory, key: SymmetricKey(size: .bits256))
        expect((try? wrongKey.load()) == nil, "wrong key rejected")
    }

    private static func testLegacyMigration() throws {
        let legacyWorkspace = """
        {"mode":"classic","splitLines":true,"history":[],"stack":[],"snippets":[],"compositions":[{
          "id":"11111111-1111-1111-1111-111111111111","name":"旧组合","components":[],"joiner":"tab"
        }]}
        """
        let ws = try JSONDecoder().decode(WorkspaceData.self, from: Data(legacyWorkspace.utf8))
        expectEqual(ws.mode, .classic)
        expectEqual(ws.splitRule, .line, "legacy splitLines:true migrates to SplitRule.line")
        expectEqual(ws.compositions.first?.name, "旧组合")
        expectEqual(ws.stackOrder, .lifo)
        expectEqual(ws.modeSwitchPolicy, .isolate)
        expectEqual(ws.stackDuplicatePolicy, .incrementUses)
        expectEqual(ws.pasteTextStyle, .plain)
        expectEqual(ws.trashAutoEmpty, .never, "legacy workspace defaults trash auto-empty to never")

        let legacyPrefs = try JSONDecoder().decode(DisplayPreferences.self,
            from: Data(#"{"petPlacement":"desktop","theme":"solid"}"#.utf8))
        expectEqual(legacyPrefs.petPlacement, .desktop)
        expectEqual(legacyPrefs.theme, .paper)
        expectEqual(legacyPrefs.accent, .apricot)
        expectEqual(legacyPrefs.menuBarIconStyle, .sheepOutline, "legacy DisplayPreferences defaults to scheme 1")

        var customPrefs = DisplayPreferences()
        customPrefs.menuBarIconStyle = .sfStack
        let roundTrippedPrefs = try JSONDecoder().decode(DisplayPreferences.self, from: JSONEncoder().encode(customPrefs))
        expectEqual(roundTrippedPrefs.menuBarIconStyle, .sfStack)
    }

    private static func testArchiveImportExport(board: NSPasteboard) throws {
        let link = "https://example.com/import"
        let pasteNow = """
        {"items":[{"appBundleID":"com.apple.Safari","text":"\(link)","baseUniformType":"public.url",
                   "timestamp":817084800,"urlData":"\(Data(link.utf8).base64EncodedString())"}],
         "applications":[{"bundleID":"com.apple.Safari","name":"Safari"}],"lists":[]}
        """
        let target = ClipboardModel(board: board, preview: true, storage: MemoryStorage())
        let import1 = try target.importArchive(ClipboardArchive.decode(Data(pasteNow.utf8)))
        expectEqual(import1.added, 1)
        expectEqual(target.history.first?.sourceAddress, link)
        let import2 = try target.importArchive(ClipboardArchive.decode(Data(pasteNow.utf8)))
        expectEqual(import2.added, 0)
        expectEqual(import2.skipped, 1)

        var draft = target.draft(for: nil)
        draft.text = "三次粘贴"
        draft.pasteCount = 3
        expect(target.saveDraft(draft))
        expect(target.saveSnippet(Snippet(name: "示例字段", value: "测试")))

        let backup = try ClipboardArchive.decode(target.exportArchive())
        let restored = ClipboardModel(board: board, preview: true, storage: MemoryStorage())
        let result = try restored.importArchive(backup)
        expectEqual(result.added, 2)
        expectEqual(restored.data.snippets.count, 1)
        let id = restored.stack[0].id
        expectEqual(restored.data.uses(for: id), 3)
        restored.clearStack()
        _ = try restored.importArchive(backup)
        expectEqual(restored.stack.first?.id, id)
        expectEqual(restored.data.uses(for: id), 3)
    }

    private static func testLegacyStackConsolidation(board: NSPasteboard) throws {
        let storage = MemoryStorage()
        let firstData = ClipboardPayload(text: "上次复制的内容")
        let latestData = ClipboardPayload(text: "第二条内容")
        let oldClip = Clip(payload: firstData, source: "测试")
        let duplicate = Clip(payload: firstData, source: "测试")
        let latest = Clip(payload: latestData, source: "测试")
        var older = WorkspaceData()
        older.history = [latest, duplicate, oldClip]
        older.stack = [oldClip.id, duplicate.id, latest.id]
        older.setUses(3, for: oldClip.id)
        let bytes = try JSONEncoder().encode(older)
        var raw = try JSONSerialization.jsonObject(with: bytes) as! [String: Any]
        raw["history"] = (raw["history"] as! [[String: Any]]).map { clip in
            var clip = clip
            clip.removeValue(forKey: "fingerprint")
            return clip
        }
        try storage.save(JSONDecoder().decode(WorkspaceData.self, from: JSONSerialization.data(withJSONObject: raw)))
        try storage.savePayload(firstData, id: oldClip.id)
        try storage.savePayload(firstData, id: duplicate.id)
        try storage.savePayload(latestData, id: latest.id)
        let model = ClipboardModel(board: board, preview: true, storage: storage)
        expectEqual(model.data.stack, [duplicate.id, latest.id])
        expectEqual(model.data.uses(for: duplicate.id), 3)
    }

    // MARK: - Suite 15: Multi-Delimiter & Structural Paragraph/List/Heading Splitting

    private static func testAdvancedSplitting(board: NSPasteboard) {
        // 1. Multi-delimiter same-level splitting (keepDelimiter true & false)
        expectEqual(
            SplitRule.custom.split("你好！今天天气真好。他说：“太棒了！”去吗？！当然。",
                                   customDelimiters: ["。", "！", "？"], keepDelimiter: true),
            ["你好！", "今天天气真好。", "他说：“太棒了！”", "去吗？！", "当然。"],
            "multi-symbol sentence delimiters keep punctuation, stacked punct, and closing quotes"
        )
        expectEqual(
            SplitRule.custom.split("苹果, 香蕉，橘子、西瓜；葡萄",
                                   customDelimiters: [",", "，", "、", "；"], keepDelimiter: false),
            ["苹果", "香蕉", "橘子", "西瓜", "葡萄"],
            "multi-symbol comma/semicolon delimiters split at the same level"
        )
        expectEqual(
            SplitRule.custom.split("A---B-C", customDelimiters: ["-", "---"], keepDelimiter: false),
            ["A", "B", "C"],
            "longest delimiter matched before shorter prefix"
        )

        // 2. Structural paragraph split: explicit & contextual headings separated from body text
        let structuredArticle = """
        如何高效写周报
        写周报最重要的是突出结果和价值，而不是罗列流水账。

        第一章 目标对齐
        首先明确本周的核心业务指标与关键里程碑。
        1.1背景说明
        随着团队规模扩大，信息同步成本显著增加。
        核心方法
        每天下班前花五分钟记录关键产出，周五按项目汇总。
        """
        expectEqual(
            SplitRule.paragraph.split(structuredArticle),
            [
                "如何高效写周报",
                "写周报最重要的是突出结果和价值，而不是罗列流水账。",
                "第一章 目标对齐",
                "首先明确本周的核心业务指标与关键里程碑。",
                "1.1背景说明",
                "随着团队规模扩大，信息同步成本显著增加。",
                "核心方法",
                "每天下班前花五分钟记录关键产出，周五按项目汇总。"
            ],
            "explicit, multi-level numeric, and contextual headings cleanly separated from body"
        )

        // Markdown # headings + Setext headings + fenced code block intact
        let markdownDoc = """
        ## 项目概览
        这是项目简介。

        技术细节
        ===
        ```python
        # this comment is inside code fence
        x = 1
        ```

        总结完毕。
        """
        expectEqual(
            SplitRule.paragraph.split(markdownDoc),
            [
                "## 项目概览",
                "这是项目简介。",
                "技术细节",
                "```python\n# this comment is inside code fence\nx = 1\n```",
                "总结完毕。"
            ],
            "markdown headings, setext headings, and fenced code blocks handled accurately"
        )

        // 3. Paragraph containing tight list, nested sub-bullets, blank line before indented sub-item, and outro
        let withLists = """
        一、本周进展
        本次迭代重点完成了以下改进：
        - 支持同时配置多个拆分符号
        - 修复段落内包含列表时的拆分异常
          - 支持嵌套子列表与缩进续行
          - 自动区分标题与正文

          - 支持带空行的缩进子项
        - 新增 Shift 多选与 ⌘Z 撤销
        下周将继续完善性能与体验。
        """
        expectEqual(
            SplitRule.paragraph.split(withLists),
            [
                "一、本周进展",
                "本次迭代重点完成了以下改进：",
                "- 支持同时配置多个拆分符号\n- 修复段落内包含列表时的拆分异常\n  - 支持嵌套子列表与缩进续行\n  - 自动区分标题与正文\n\n  - 支持带空行的缩进子项\n- 新增 Shift 多选与 ⌘Z 撤销",
                "下周将继续完善性能与体验。"
            ],
            "lists inside paragraphs stay cohesive and cleanly separated from intro, heading, and outro"
        )

        // Non-list abbreviations / decimals must NOT falsely trigger list blocks
        let proseEdge = "U.S. economy grew steadily this quarter.\n3.14是常用的圆周率近似值。"
        expectEqual(SplitRule.paragraph.split(proseEdge), [proseEdge], "U.S. and 3.14 stay inside prose paragraph")

        // 4. Live ClipboardModel multi-delimiter add/remove + auto-split in Stack mode
        let model = ClipboardModel(board: board, preview: true, storage: MemoryStorage())
        model.setSplitRule(.custom)
        model.setCustomSplitDelimiters(["。", "！"], keepDelimiter: true)
        model.addCustomSplitDelimiter("？")
        expectEqual(model.data.customSplitDelimiters, ["。", "！", "？"])
        expectEqual(model.data.customSplitKeepDelimiter, true)

        copyText("第一句。第二句！第三句？", to: board, model: model)
        expectEqual(model.stack.map(\.title), ["第一句。", "第二句！", "第三句？"])

        model.removeCustomSplitDelimiter("！")
        expectEqual(model.data.customSplitDelimiters, ["。", "？"])
        expectEqual(SplitRule.custom.pillTitle(customDelimiters: model.data.customSplitDelimiters),
                    L("split.custom.shortFmt", "。 ？"))
    }

    // MARK: - Suite 16: Multi-Select, Delete to Trash, Cmd+Z Undo & Timed Auto-Empty

    private static func testMultiSelectDeleteUndoAndAutoEmpty(board: NSPasteboard) throws {
        let storage = MemoryStorage()
        let model = ClipboardModel(board: board, preview: true, storage: storage)
        expectEqual(model.data.trashAutoEmpty, .never, "default auto-empty trash policy is .never")

        for i in 1...6 { copyText("项目\(i)", to: board, model: model) }
        let clips = model.history // [项目6, 项目5, 项目4, 项目3, 项目2, 项目1]
        expectEqual(clips.count, 6)
        // Give 项目4 3 remaining uses in the middle of the stack to verify exact Undo restoration
        let clip4 = clips[2]
        model.adjustUses(for: clip4.id, delta: 2)
        expectEqual(model.data.uses(for: clip4.id), 3)
        let originalStack = model.data.stack

        // 1. HistoryInteraction Shift+Click, Cmd+Click, Shift+Arrows, Cmd+A
        let interaction = HistoryInteraction()
        let vp = UUID()
        interaction.attachViewport(vp, items: clips.map(\.id), deleteScope: .history)

        // Plain click on index 1 -> Shift+Click on index 3 selects [1, 2, 3]
        expect(!interaction.handleTap(on: clips[1], modifiers: [], resolve: { model.record($0) }))
        expectEqual(interaction.orderedSelectedIDs(), [clips[1].id])
        expect(!interaction.handleTap(on: clips[3], modifiers: .shift, resolve: { model.record($0) }))
        expectEqual(interaction.orderedSelectedIDs(), [clips[1].id, clips[2].id, clips[3].id], "Shift+Click selects contiguous range")

        // Cmd+Click toggles index 5 on, then toggles index 2 off
        expect(!interaction.handleTap(on: clips[5], modifiers: .command, resolve: { model.record($0) }))
        expectEqual(interaction.orderedSelectedIDs(), [clips[1].id, clips[2].id, clips[3].id, clips[5].id])
        expect(!interaction.handleTap(on: clips[2], modifiers: .command, resolve: { model.record($0) }))
        expectEqual(interaction.orderedSelectedIDs(), [clips[1].id, clips[3].id, clips[5].id])

        // Shift+Down extends selection cleanly from anchor
        interaction.select(clips[1])
        expect(interaction.navigate(by: 1, extendSelection: true, resolve: { model.record($0) }))
        expect(interaction.navigate(by: 1, extendSelection: true, resolve: { model.record($0) }))
        expectEqual(interaction.orderedSelectedIDs(), [clips[1].id, clips[2].id, clips[3].id], "Shift+Down extends range")
        expectEqual(interaction.nextSelectionID(afterRemoving: Set(interaction.orderedSelectedIDs())), clips[4].id)

        // Select All
        interaction.selectAll(resolve: { model.record($0) })
        expectEqual(interaction.selectedIDs.count, 6, "Cmd+A selects all items")

        // 2. Soft-delete selected range [clips[1], clips[2], clips[3]] into Trash
        let targetIDs = [clips[1].id, clips[2].id, clips[3].id]
        expectEqual(model.softDeleteClips(targetIDs, fromStackOnly: false), 3)
        expectEqual(model.history.count, 3, "deleted clips hidden from history")
        expectEqual(model.stack.count, 3, "deleted clips also removed from stack")
        expectEqual(model.data.trash.count, 3, "deleted clips placed in Trash")
        expect(model.data.trash.allSatisfy { $0.reason == .deleted }, "trash reason recorded as .deleted")

        // Verify Backup Archive invariants remain valid with .deleted items in Trash
        let exported = try model.exportArchive()
        _ = try ClipboardArchive.decode(exported)

        // 3. Cmd+Z Undo restores exact History visibility, Trash state, Stack order & remainingUses!
        expect(model.canUndo)
        expect(model.undoLastAction(), "Cmd+Z undo succeeds")
        expectEqual(model.history.count, 6, "all 3 clips restored to history")
        expect(model.data.trash.isEmpty, "trash cleared back to prior state")
        expectEqual(model.data.stack, originalStack, "exact original stack order restored")
        expectEqual(model.data.uses(for: clip4.id), 3, "exact remainingUses restored")

        // 4. Delete in Stack-only mode puts into Trash as .popped while keeping History intact, and Cmd+Z undoes it
        expectEqual(model.softDeleteClips([clips[0].id, clips[1].id], fromStackOnly: true), 2)
        expectEqual(model.history.count, 6, "stack-only delete preserves history")
        expectEqual(model.stack.count, 4)
        expect(model.data.trash.allSatisfy { $0.reason == .popped })
        expect(model.undoLastAction())
        expectEqual(model.data.stack, originalStack)

        // 5. Restore single .deleted clip from Trash + Consecutive copy ignores deleted top clip
        let topID = clips[0].id
        model.deleteClip(topID)
        expect(!model.history.contains { $0.id == topID })
        // Copying the exact same text while original is in Trash creates a fresh entry, not merging into Trash
        copyText("项目6", to: board, model: model)
        expectEqual(model.history.first?.totalCopies, 1, "copying deleted text creates fresh entry instead of reviving trash")
        model.restoreFromTrash(topID)
        expect(model.history.contains { $0.id == topID }, "restoreFromTrash brings .deleted clip back into history")

        // 6. Safe emptyTrash permanently purges .deleted items while keeping top-level .popped history
        let deletedID = clips[4].id
        let poppedID = clips[5].id
        model.deleteClip(deletedID)
        _ = model.softDeleteClips([poppedID], fromStackOnly: true)
        model.emptyTrash(deleteFromHistory: false)
        expect(model.data.trash.isEmpty)
        expect(!model.history.contains { $0.id == deletedID } && (try? storage.payload(deletedID)) == nil,
               "emptying trash permanently purges .deleted clips and payloads")
        expect(model.history.contains { $0.id == poppedID } && (try? storage.payload(poppedID)) != nil,
               "emptying trash preserves top-level .popped history")

        // 7. Timed auto-empty policy (.never vs .sevenDays)
        let timedStorage = MemoryStorage()
        let timedModel = ClipboardModel(board: board, preview: true, storage: timedStorage)
        copyText("旧已删", to: board, model: timedModel)
        copyText("旧出栈", to: board, model: timedModel)
        copyText("新已删", to: board, model: timedModel)
        let oldDel = timedModel.history[2].id
        let oldPop = timedModel.history[1].id
        let freshDel = timedModel.history[0].id

        var manual = timedModel.data
        manual.removeFromStack(oldDel)
        manual.removeFromStack(oldPop)
        manual.removeFromStack(freshDel)
        let now = Date()
        let tenDaysAgo = now.addingTimeInterval(-10 * 24 * 3600)
        let twoDaysAgo = now.addingTimeInterval(-2 * 24 * 3600)
        manual.trash = [
            DiscardedNote(id: oldDel, discardedAt: tenDaysAgo, byteCount: 16, reason: .deleted),
            DiscardedNote(id: oldPop, discardedAt: tenDaysAgo, byteCount: 16, reason: .popped),
            DiscardedNote(id: freshDel, discardedAt: twoDaysAgo, byteCount: 16, reason: .deleted)
        ]
        try timedStorage.save(manual)

        // Default .never must NEVER purge anything on load or explicit sweep
        let neverModel = ClipboardModel(board: board, preview: true, storage: timedStorage)
        expectEqual(neverModel.data.trashAutoEmpty, .never)
        expectEqual(neverModel.data.trash.count, 3, ".never policy preserves all trash items indefinitely")
        expectEqual(neverModel.purgeExpiredTrash(now: now), 0)

        // Switching to .sevenDays purges 10-day-old items, preserves 2-day-old item, and keeps top-level .popped history
        neverModel.setTrashAutoEmpty(.sevenDays)
        expectEqual(neverModel.data.trash.map(\.id), [freshDel], "only unexpired trash item remains after 7-day sweep")
        expect(!neverModel.data.history.contains { $0.id == oldDel } && (try? timedStorage.payload(oldDel)) == nil,
               "expired .deleted item permanently removed from history & storage")
        expect(neverModel.history.contains { $0.id == oldPop } && (try? timedStorage.payload(oldPop)) != nil,
               "expired .popped item stays safely in main copy history")
    }

    private static func testLocalization(board: NSPasteboard) throws {
        let original = AppLocalization.shared.currentLanguage
        defer { AppLocalization.shared.setLanguage(original) }

        // 1. All 5 .lproj Localizable.strings & InfoPlist.strings exist, have identical keys, zero blanks & zero WoolClip remnants
        guard let base = AppLocalization.shared.stringsDictionary(for: "zh-Hans") else {
            expect(false, "zh-Hans.lproj/Localizable.strings must be loadable")
            return
        }
        expect(base.count >= 250, "zh-Hans strings bundle should contain full UI catalog")
        let baseKeys = Set(base.keys)

        for code in AppLanguage.supportedCodes {
            guard let dict = AppLocalization.shared.stringsDictionary(for: code),
                  let info = AppLocalization.shared.stringsDictionary(for: code, table: "InfoPlist") else {
                expect(false, "\(code).lproj bundles must load cleanly")
                continue
            }
            expectEqual(Set(dict.keys), baseKeys, "\(code) must have identical key set to zh-Hans")
            expect(dict.values.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty },
                   "\(code) must not contain empty values")
            expect(dict.values.allSatisfy { !$0.localizedCaseInsensitiveContains("woolclip") },
                   "\(code) must not contain legacy WoolClip brand")
            expect(info["CFBundleDisplayName"]?.isEmpty == false, "\(code) InfoPlist.strings must define CFBundleDisplayName")
        }

        // 2. System language resolution across regions
        expectEqual(AppLanguage.resolvePreferredCode(["zh-Hant-TW"]), "zh-Hant")
        expectEqual(AppLanguage.resolvePreferredCode(["zh-HK"]), "zh-Hant")
        expectEqual(AppLanguage.resolvePreferredCode(["zh-Hans-CN"]), "zh-Hans")
        expectEqual(AppLanguage.resolvePreferredCode(["en-US"]), "en")
        expectEqual(AppLanguage.resolvePreferredCode(["ja-JP"]), "ja")
        expectEqual(AppLanguage.resolvePreferredCode(["ko-KR"]), "ko")

        // 3. Live in-app language switching updates UI model labels & DisplayPreferences persistence
        let model = ClipboardModel(board: board, preview: true, storage: MemoryStorage())
        model.setLanguage(.en)
        expectEqual(PasteMode.stack.title, "Paste Stack")
        expectEqual(WorkspaceSection.trash.title, "Trash")
        expectEqual(L("app.name"), "SnugPaste")

        model.setLanguage(.zhHant)
        expectEqual(WorkspaceSection.trash.title, "垃圾桶")
        expectEqual(L("common.copy"), "拷貝")

        model.setLanguage(.ja)
        expectEqual(WorkspaceSection.trash.title, "ゴミ箱")
        expectEqual(L("app.name"), "SnugPaste")

        model.setLanguage(.ko)
        expectEqual(WorkspaceSection.trash.title, "휴지통")
        expectEqual(L("app.name"), "SnugPaste")

        // DisplayPreferences JSON round-trip preserves chosen language
        let encoded = try JSONEncoder().encode(model.displayPreferences)
        let decoded = try JSONDecoder().decode(DisplayPreferences.self, from: encoded)
        expectEqual(decoded.language, .ko)
    }

    private static func testPasteTargetGuard(board: NSPasteboard) {
        let textContent = PasteContentCapabilities(kind: .text, hasTextData: true)
        let fileContent = PasteContentCapabilities(kind: .file, hasFileURLs: true)
        let imageFileContent = PasteContentCapabilities(kind: .image, hasFileURLs: true, hasImageData: true)
        let rawImageContent = PasteContentCapabilities(kind: .image, hasFileURLs: false, hasImageData: true)
        let customObjContent = PasteContentCapabilities(kind: .other)

        func snap(
            bundleID: String? = "com.apple.Safari",
            content: PasteContentCapabilities = PasteContentCapabilities(kind: .text, hasTextData: true),
            trusted: Bool = true,
            hasWindow: Bool = true,
            error: AXError = .success,
            role: String? = nil,
            subrole: String? = nil,
            isEnabled: Bool? = true,
            isValueSettable: Bool = false,
            isSelectedTextSettable: Bool = false,
            hasInsertionPoint: Bool = false,
            isAXEditable: Bool? = nil,
            hasEditableAncestor: Bool = false,
            webAreaURL: String? = nil,
            justPrimed: Bool = false
        ) -> PasteTargetSnapshot {
            PasteTargetSnapshot(
                bundleID: bundleID, content: content, accessibilityTrusted: trusted,
                hasFocusedWindow: hasWindow, focusedElementError: error,
                role: role, subrole: subrole, isEnabled: isEnabled,
                isValueSettable: isValueSettable, isSelectedTextSettable: isSelectedTextSettable,
                hasInsertionPoint: hasInsertionPoint, isAXEditable: isAXEditable,
                hasEditableAncestor: hasEditableAncestor, webAreaURL: webAreaURL,
                justPrimedManualAX: justPrimed
            )
        }

        // 1. No-cursor text & invalid-target scenarios MUST return .notEditable so the stack does NOT pop!
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.Safari", content: textContent, role: "AXWebArea")),
                    .notEditable, "reading webpage with no cursor must not pop text")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.Safari", content: rawImageContent, role: "AXImage", webAreaURL: "https://en.wikipedia.org/wiki/MacOS")),
                    .notEditable, "clicking read-only webpage <img> must not pop raw image")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.Notes", content: textContent, role: "AXOutline")),
                    .notEditable, "Notes sidebar list with no cursor must not pop text")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.mail", content: textContent, role: "AXTable")),
                    .notEditable, "Mail message list with no cursor must not pop text")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.tencent.xinWeChat", content: textContent, role: "AXScrollArea")),
                    .notEditable, "WeChat chat history without cursor must not pop plain text")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.Safari", content: textContent, hasWindow: false, error: .noValue)),
                    .notEditable, "app with no open windows must not pop")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.finder", content: textContent, role: "AXList")),
                    .notEditable, "Finder folder view cannot paste plain text")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.finder", content: rawImageContent, role: "AXList")),
                    .notEditable, "stock Finder folder cannot paste raw PNG bytes without file URL")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.Terminal", content: rawImageContent, role: "AXWindow")),
                    .notEditable, "Terminal cannot paste raw image bytes without file URL")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.Notes", content: textContent, role: "AXTextField", isEnabled: false, isValueSettable: true)),
                    .notEditable, "disabled text field must not pop")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.systempreferences", content: textContent, role: "AXSlider", isValueSettable: true)),
                    .notEditable, "non-text settable slider must not count as text cursor")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.Safari", content: textContent, role: "AXTextArea", isValueSettable: false, isSelectedTextSettable: false)),
                    .notEditable, "read-only browser textarea must not pop")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.microsoft.Excel", content: textContent, role: "AXButton")),
                    .notEditable, "toolbar button even in spreadsheet app must not pop")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.microsoft.VSCode", content: textContent, role: "AXTree")),
                    .notEditable, "VS Code file explorer sidebar must not pop plain text")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.Preview", content: textContent, role: "AXScrollArea")),
                    .notEditable, "Preview viewing PDF without annotation cursor must not pop plain text")

        // 2. Multi-type & non-cursor boundary cases that MUST return .editable!
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.finder", content: imageFileContent, hasWindow: false, role: "AXGroup")),
                    .editable, "Finder Desktop/folder MUST accept copied image files (.png/.jpg with fileURL) even without cursor!")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.finder", content: imageFileContent, role: "AXOutline")),
                    .editable, "Finder list folder MUST accept copied image files!")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.finder", content: fileContent, role: "AXList")),
                    .editable, "Finder folder accepts general file paste")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.finder", content: rawImageContent, role: "AXImage")),
                    .editable, "Finder Get Info icon well accepts raw image paste")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.finder", content: textContent, role: "AXTextField", isValueSettable: true)),
                    .editable, "Finder inline rename field accepts text paste")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.binarynights.ForkLift-3", content: rawImageContent, role: "AXOutline")),
                    .editable, "third-party file managers accept raw image paste-to-file")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.microsoft.VSCode", content: imageFileContent, role: "AXTree")),
                    .editable, "VS Code Explorer tree accepts copied image/file paste into folder")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "md.obsidian", content: rawImageContent, role: "AXOutline")),
                    .editable, "Obsidian file tree accepts image paste")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.tencent.xinWeChat", content: rawImageContent, role: "AXScrollArea")),
                    .editable, "WeChat conversation window accepts image paste without text cursor")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.hnc.Discord", content: fileContent, role: "AXList")),
                    .editable, "Discord channel accepts file attachment paste without text cursor")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.Photos", content: rawImageContent, role: "AXGroup")),
                    .editable, "Photos library accepts image paste without text cursor")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.Preview", content: rawImageContent, role: "AXScrollArea")),
                    .editable, "Preview document accepts overlay image paste")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.Terminal", content: imageFileContent, role: "AXWindow")),
                    .editable, "Terminal accepts copied image file (pastes shell file path)")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.mitchellh.ghostty", content: textContent, role: "AXWindow")),
                    .editable, "GPU terminal emulator window accepts text paste")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.Safari", content: textContent, role: "AXTextField", isValueSettable: true)),
                    .editable, "Safari address bar / input field")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.google.Chrome", content: textContent, role: "AXGroup", hasEditableAncestor: true)),
                    .editable, "Chrome contenteditable block (Notion/Gmail/Docs)")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.google.Chrome", content: rawImageContent, role: "AXWebArea", webAreaURL: "https://github.com/rayeeeai/SnugPaste/issues/1")),
                    .editable, "GitHub/ChatGPT web upload page accepts screenshot paste")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.google.Chrome", content: textContent, role: "AXWebArea", webAreaURL: "https://github.com/rayeeeai/SnugPaste/issues/1")),
                    .notEditable, "GitHub page without cursor must NOT pop plain text")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.google.Chrome", content: textContent, role: "AXWebArea", webAreaURL: "https://www.figma.com/design/abc")),
                    .editable, "Browser Figma web canvas accepts all content types")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.Spotlight", content: textContent, hasWindow: false, role: "AXTextField", isValueSettable: true)),
                    .editable, "Spotlight non-activating floating panel text field")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.microsoft.Excel", content: textContent, role: "AXCell")),
                    .editable, "Excel selected cell accepts paste")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.figma.Desktop", content: textContent, role: "AXGroup")),
                    .editable, "Figma canvas accepts paste")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.iWork.Pages", content: textContent, role: "AXLayoutArea")),
                    .editable, "Pages AXLayoutArea accepts paste")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.apple.iCal", content: customObjContent, role: "AXGroup")),
                    .editable, "custom non-text app object (.other) pastes without text cursor")

        // 3. Fail-open (.unknown) when Accessibility isn't granted, IPC fails, or Electron AX was just primed
        expectEqual(PasteTargetInspector.evaluate(snap(trusted: false, error: .apiDisabled)),
                    .unknown, "untrusted Accessibility fails open")
        expectEqual(PasteTargetInspector.evaluate(snap(error: .cannotComplete)),
                    .unknown, "AX IPC timeout/error fails open")
        expectEqual(PasteTargetInspector.evaluate(snap(bundleID: "com.microsoft.VSCode", role: "AXWindow", justPrimed: true)),
                    .unknown, "just-primed Electron app fails open during initial AX tree build")

        // 4. End-to-end ClipboardModel.preparePaste:
        //    (a) copied image file (.png with fileURL) is detected with hasFileURLs=true + hasImageData=true -> Finder accepts!
        let model = ClipboardModel(board: board, preview: true, storage: MemoryStorage())
        let pngURL = URL(fileURLWithPath: "/tmp/sample-photo.png")
        let imageFilePayload = ClipboardPayload(file: pngURL)
        expectEqual(imageFilePayload.detectedKind, .image, "image file classifies as .image")
        _ = imageFilePayload.write(to: board)
        model.captureIfChanged(source: "Finder", bundle: "com.apple.finder")
        let finderImagePaste = model.preparePaste(source: "Finder", bundle: "com.apple.finder", targetVerdict: { content in
            expectEqual(content.kind, .image, "clip kind is .image")
            expect(content.hasFileURLs, "copied image file MUST carry hasFileURLs == true")
            expect(content.hasImageData, "copied image file carries hasImageData == true")
            return PasteTargetInspector.evaluate(snap(bundleID: "com.apple.finder", content: content, role: "AXOutline"))
        })
        expectEqual(finderImagePaste, .prepared, "pasting copied image file into Finder folder MUST succeed!")
        expect(model.stack.isEmpty, "image file popped cleanly after Finder accepted")

        //    (b) plain text without cursor preserves stack, uses, trash & clipboard!
        model.setAutoReturnToClassic(true)
        copyText("第一项", to: board, model: model)
        copyText("第二项", to: board, model: model)
        let topID = model.stack[0].id
        model.adjustUses(for: topID, delta: 1) // 2 uses remaining on top item
        expectEqual(model.stack.map(\.title), ["第二项", "第一项"])
        expectEqual(model.data.uses(for: topID), 2)

        var receivedHUDs: [HUDNotice] = []
        let sub = model.hudNotices.sink { receivedHUDs.append($0) }
        defer { sub.cancel() }

        let beforeChangeCount = board.changeCount
        let blocked = model.preparePaste(source: "Safari", bundle: "com.apple.Safari", targetVerdict: { content in
            expectEqual(content.kind, .text, "targetVerdict receives top clip capabilities")
            expect(!content.hasFileURLs && content.hasTextData)
            return .notEditable
        })
        expectEqual(blocked, .blocked, "Cmd+V without cursor must be blocked")
        expectEqual(model.stack.map(\.title), ["第二项", "第一项"], "stack top must NOT be popped when there is no cursor")
        expectEqual(model.data.uses(for: topID), 2, "remaining uses must NOT decrement when there is no cursor")
        expectEqual(model.data.trash.count, 1, "only previously pasted image file is in trash")
        expectEqual(model.data.mode, .stack, "auto-return to classic must NOT fire")
        expectEqual(board.changeCount, beforeChangeCount, "system pasteboard must NOT be overwritten when blocked")

        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        expect(receivedHUDs.contains { $0.title == L("hud.noCursorTitle") },
               "no-cursor HUD notice should be emitted")

        let prepared = model.preparePaste(source: "Safari", bundle: "com.apple.Safari", targetVerdict: { _ in .editable })
        expectEqual(prepared, .prepared, "Cmd+V with active cursor proceeds normally")
        expectEqual(board.string(forType: .string), "第二项")
        expectEqual(model.data.uses(for: topID), 1, "first real paste decrements uses from 2 to 1")
    }
}
