import SwiftUI
import UIKit

// MARK: - Design

enum MailAIDesign {
    static let navyText = AppTheme.textPrimary
    static let groupedBackground = AppTheme.bgPrimary
    static let cardFill = AppTheme.cardFill
}

// MARK: - Premium upsell

struct PremiumUpsellBanner: View {
    let isSubscribed: Bool
    let onTap: () -> Void

    var body: some View {
        Group {
            if !isSubscribed {
                Button(action: onTap) {
                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.white.opacity(0.22))
                            Image(systemName: "crown.fill")
                                .font(.title3)
                                .foregroundStyle(.white)
                        }
                        .frame(width: 48, height: 48)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Upgrade to Premium")
                                .font(.headline)
                                .foregroundStyle(.white)
                            Text("Unlock all features and unlimited emails")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.88))
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer(minLength: 0)

                        Image(systemName: "chevron.right")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.95))
                    }
                    .padding(16)
                    .background(
                        LinearGradient(
                            colors: [
                                Color(red: 12 / 255, green: 38 / 255, blue: 62 / 255),
                                AppTheme.accent,
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Card editor (mockup-style)

struct MailAIEditorCard: View {
    let iconName: String
    let title: String
    let placeholder: String
    @Binding var text: String
    var minHeight: CGFloat = 160

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: iconName)
                    .foregroundStyle(AppTheme.accent)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(MailAIDesign.navyText)
            }

            ZStack(alignment: .topLeading) {
                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(placeholder)
                        .foregroundStyle(Color.secondary.opacity(0.85))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 16)
                        .allowsHitTesting(false)
                }

                TextEditor(text: $text)
                    .frame(minHeight: minHeight)
                    .padding(8)
                    .modifier(EditorScrollBackgroundHidden())
                    .foregroundStyle(Color.primary)
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(MailAIDesign.cardFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.secondary.opacity(0.28), lineWidth: 1)
            )
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(UIColor.systemBackground))
        )
        .shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: 4)
    }
}

// MARK: - Selection capsule row

struct MailAISelectionRowCapsule<Content: View>: View {
    let label: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(label.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.secondary)

            content()
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color(UIColor.systemBackground))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.secondary.opacity(0.22), lineWidth: 1)
                )
        }
    }
}

// MARK: - Native tab toolbar

extension View {
    func mailAIDefaultScreenBackground() -> some View {
        background(MailAIDesign.groupedBackground.ignoresSafeArea())
    }

    func mailAIScreenTrailingToolbar(showSettingsSheet: Binding<Bool>) -> some View {
        toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showSettingsSheet.wrappedValue = true
                } label: {
                    Image(systemName: "gearshape.fill")
                }
                .accessibilityLabel("Settings")
            }
        }
    }
}

// MARK: - TextEditor background (iOS 16+ API)

private struct EditorScrollBackgroundHidden: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.scrollContentBackground(.hidden)
        } else {
            content
        }
    }
}

// MARK: - Floating Prompt

struct FloatingLabelField: View {
    let title: String
    @Binding var text: String

    private var trimmedEmpty: Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            ZStack(alignment: .topLeading) {
                TextEditor(text: $text)
                    .frame(minHeight: 88)
                    .padding(8)
                    .modifier(EditorScrollBackgroundHidden())
                    .foregroundStyle(Color.primary)
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(UIColor.secondarySystemGroupedBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(trimmedEmpty ? Color.secondary.opacity(0.35) : AppTheme.accent.opacity(0.4),
                                  lineWidth: 1)
            )
        }
    }
}

struct LargePromptEditor: View {
    let title: String
    @Binding var text: String
    let placeholder: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder)
                        .foregroundStyle(.tertiary)
                        .padding(16)
                        .allowsHitTesting(false)
                }

                TextEditor(text: $text)
                    .frame(minHeight: 180)
                    .padding(12)
                    .modifier(EditorScrollBackgroundHidden())
                    .foregroundStyle(Color.primary)
            }
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(UIColor.secondarySystemGroupedBackground))
            )
        }
    }
}

// MARK: - Chip Palette

struct ChipPalette<Item: RawRepresentable & CaseIterable & Hashable & Identifiable>: View where Item.RawValue == String {
    let title: String
    let items: [Item]
    @Binding var selection: Item
    var requiresProCheck: ((Item) -> Bool)?
    var isSubscriber: Bool
    let onBlocked: () -> Void

    private let columns = [GridItem(.adaptive(minimum: 120), spacing: 10)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(items) { item in
                    let needsPro = requiresProCheck?(item) ?? false
                    let gated = needsPro && !isSubscriber

                    ChipToneButton(title: item.rawValue,
                                   subtitle: gated ? "(Pro)" : nil,
                                   isSelected: selection == item) {
                        if needsPro && !isSubscriber {
                            onBlocked()
                            return
                        }

                        selection = item
                    }
                }
            }
        }
    }
}

private struct ChipToneButton: View {
    let title: String
    var subtitle: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .multilineTextAlignment(.leading)

                if let subtitle {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? AppTheme.accent.opacity(0.18)
                        : Color(UIColor.secondarySystemFill))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(AppTheme.accent.opacity(isSelected ? 0.8 : 0.2), lineWidth: 1)
            )
            .foregroundStyle(Color.primary)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Streaming Indicator

struct StreamingDots: View {
    @State private var bounce = false

    var body: some View {
        HStack(spacing: 12) {
            ForEach(0 ..< 3, id: \.self) { index in
                Circle()
                    .fill(AppTheme.accent)
                    .frame(width: 8, height: 8)
                    .scaleEffect(bounce ? 1.2 : 0.85)
                    .animation(
                        Animation.easeInOut(duration: 0.65)
                            .repeatForever(autoreverses: true)
                            .delay(Double(index) * 0.22),
                        value: bounce
                    )
            }
        }
        .onAppear { bounce.toggle() }
        .padding(.horizontal, 4)
        .accessibilityHidden(true)
    }
}
