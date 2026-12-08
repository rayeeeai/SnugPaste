import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct StackDraft: Identifiable {
    var id = UUID()
    let clip: Clip?
    let original: ClipboardPayload?
    var text: String
    var address: String
    var pasteCount = 1
    var file: URL?

    var isEditableText: Bool { original == nil || original?.plainText != nil }
    var canSave: Bool {
        let hasPayload = file != nil || original != nil && !isEditableText || !text.trimmed.isEmpty
        return hasPayload && (1...WorkspaceData.pasteLimit).contains(pasteCount) && (address.trimmed.isEmpty || ClipboardPayload.address(address) != nil)
    }
}

struct StackEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.woolAccent) private var accent
    @ViewState var draft: StackDraft
    @ViewState private var importing = false
    @ViewState private var failed = false
    let save: (StackDraft) -> Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text(draft.clip == nil ? L("editor.title.new") : L("editor.title.edit"))
                .font(.system(size: 18, weight: .semibold))

            if let file = draft.file {
                HStack(spacing: 8) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: file.path))
                        .resizable().scaledToFit().frame(width: 24, height: 24)
                    Text(file.lastPathComponent).font(.system(size: 13, weight: .medium)).lineLimit(1)
                    Spacer()
                    Button(L("common.remove")) { draft.file = nil }.buttonStyle(.link)
                }
                .padding(10)
                .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else if draft.isEditableText {
                TextEditor(text: $draft.text)
                    .font(.system(size: 13))
                    .frame(height: 110)
                    .padding(4)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75))
                    .accessibilityLabel(L("editor.content.a11y"))
            } else if let clip = draft.clip {
                Label(clip.title, systemImage: clip.displayKind.icon).lineLimit(1)
            }

            HStack {
                Button(draft.clip == nil ? L("editor.pickFile.new") : L("editor.pickFile.change")) { importing = true }
                    .controlSize(.small)
                Spacer()
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(L("editor.sourceUrl")).font(.system(size: 11.5)).foregroundStyle(Color.quiet)
                TextField("https://...", text: $draft.address).textFieldStyle(.roundedBorder)
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("editor.remainingUses")).font(.system(size: 13, weight: .medium))
                    Text(L("editor.remainingUses.sub")).font(.system(size: 11)).foregroundStyle(Color.quiet)
                }
                Spacer()
                TextField(L("editor.countPlaceholder"), value: $draft.pasteCount, format: .number.grouping(.never))
                    .textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing).frame(width: 52)
                    .accessibilityLabel(L("editor.remainingUses"))
                Stepper(L("editor.adjustCount"), value: $draft.pasteCount, in: 1...WorkspaceData.pasteLimit).labelsHidden()
            }

            if failed {
                Text(L("editor.saveFailed"))
                    .font(.system(size: 12))
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button(L("common.cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(L("common.save")) { if save(draft) { dismiss() } else { failed = true } }
                    .buttonStyle(.borderedProminent)
                    .tint(accent.buttonFill)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!draft.canSave)
            }
            .padding(.top, 2)
        }
        .padding(22)
        .frame(width: 430)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
            if let file = (try? result.get())?.first { draft.file = file }
        }
    }
}

struct ClipSourceBadge: View {
    let icon: NSImage?
    let clip: Clip
    let size: CGFloat

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let swatch = clip.colorSwatch {
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .fill(Color(nsColor: swatch))
                        .overlay(
                            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.16), lineWidth: 0.75)
                        )
                        .padding(3)
                } else if let icon {
                    Image(nsImage: icon).resizable().scaledToFit().padding(2)
                } else {
                    Image(systemName: clip.displayKind.icon)
                        .font(.system(size: size * 0.42, weight: .medium))
                        .foregroundStyle(clip.displayKind.badgeTint)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(clip.displayKind.badgeTint.opacity(0.13),
                                    in: RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
                }
            }
            .frame(width: size, height: size)

            // Crisp corner semantic kind badge when displaying an app icon
            if icon != nil && clip.colorSwatch == nil && clip.displayKind != .text {
                Image(systemName: clip.displayKind.icon)
                    .font(.system(size: max(7, size * 0.25), weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: max(13, size * 0.42), height: max(13, size * 0.42))
                    .background(clip.displayKind.badgeTint, in: Circle())
                    .overlay(Circle().strokeBorder(Color(nsColor: .controlBackgroundColor), lineWidth: 1.25))
                    .offset(x: 2, y: 2)
            }
        }
        .frame(width: size, height: size)
        .help("\(clip.source) · \(clip.displayKind.title)")
        .accessibilityHidden(true)
    }
}

struct ClipPreview: View {
    @ObservedObject var model: ClipboardModel
    let clip: Clip
    var width: CGFloat = 62
    var height: CGFloat = 40

    var body: some View {
        Group {
            if let image = model.thumbnail(for: clip) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .accessibilityLabel(L("editor.imagePreview.a11y"))
            } else {
                Image(systemName: "photo")
                    .font(.system(size: 14))
                    .foregroundStyle(Color.quiet)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: width, height: height)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.09), lineWidth: 0.5)
        )
        .onAppear { model.loadDetails(for: clip) }
    }
}
