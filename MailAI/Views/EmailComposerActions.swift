import SwiftUI
import UIKit

// MARK: - Output Controls

struct EmailOutputAccessory: View {
    let text: String
    let onRegenerate: () -> Void
    let onSave: () -> Void
    @State private var exportPresentation: ExportedFile?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                Button {
                    UIPasteboard.general.string = text
                } label: {
                    Label("Copy", systemImage: "doc.on.doc.fill")
                }
                .buttonStyle(.borderedProminent)

                Button {
                    onRegenerate()
                } label: {
                    Label("Regenerate", systemImage: "arrow.clockwise.circle.fill")
                }
                .buttonStyle(.bordered)

                Button {
                    onSave()
                } label: {
                    Label("Save", systemImage: "folder.badge.plus")
                }
                .buttonStyle(.bordered)

                Button {
                    exportTXTIfPossible()
                } label: {
                    Label("Share .txt", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .sheet(item: $exportPresentation) { exported in
            ActivityView(activityItems: [exported.url])
        }
    }

    private func exportTXTIfPossible() {
        let filename = UUID().uuidString + ".txt"
        let dir = FileManager.default.temporaryDirectory
        let url = dir.appendingPathComponent(filename)
        guard let data = text.data(using: .utf8) else { return }
        try? data.write(to: url, options: .atomic)
        exportPresentation = ExportedFile(url: url)
    }

    private struct ExportedFile: Identifiable {
        let id = UUID()
        let url: URL
    }

}

// MARK: - Activity View

struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context _: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_: UIActivityViewController, context _: Context) {}
}


struct MarkdownStyledOutput: View {
    let markdown: String

    var body: some View {
        if let attributed = try? AttributedString(markdown: markdown) {
            Text(attributed)
                .font(.body)
                .foregroundStyle(Color.primary)
                .textSelection(.enabled)
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        } else {
            Text(markdown)
                .font(.body.monospaced())
                .textSelection(.enabled)
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(UIColor.secondarySystemGroupedBackground),
                              in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}

struct UsageRibbon: View {
    let subtitle: String

    var body: some View {
        VStack(spacing: 4) {
            Text(subtitle)
                .font(.footnote)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(.thinMaterial)
    }
}
