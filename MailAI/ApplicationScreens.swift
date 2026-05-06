import StoreKit
import SwiftUI
import UIKit

// MARK: - Main Tabs

enum MailAITab: Hashable {
    case write
    case reply
    case grammar
    case templates
    case human
}

struct MainTabView: View {
    @State private var selected: MailAITab = .write
    @State private var showSettings = false
    @State private var showPaywall = false

    var body: some View {
        TabView(selection: $selected) {
            NavigationView {
                EmailGeneratorExperience(showPaywall: $showPaywall)
                    .navigationTitle("Write")
                    .navigationBarTitleDisplayMode(.inline)
                    .mailAIScreenTrailingToolbar(showSettingsSheet: $showSettings)
            }
            .tabItem {
                Label("Write", systemImage: "pencil.circle")
            }
            .tag(MailAITab.write)

            NavigationView {
                SmartReplyExperience(showPaywall: $showPaywall)
                    .navigationTitle("Reply")
                    .navigationBarTitleDisplayMode(.inline)
                    .mailAIScreenTrailingToolbar(showSettingsSheet: $showSettings)
            }
            .tabItem {
                Label("Reply", systemImage: "arrowshape.turn.up.left")
            }
            .tag(MailAITab.reply)

            NavigationView {
                GrammarExperience(showPaywall: $showPaywall)
                    .navigationTitle("Grammar")
                    .navigationBarTitleDisplayMode(.inline)
                    .mailAIScreenTrailingToolbar(showSettingsSheet: $showSettings)
            }
            .tabItem {
                Label("Grammar", systemImage: "text.magnifyingglass")
            }
            .tag(MailAITab.grammar)

            NavigationView {
                TemplatesLibraryView(showPaywall: $showPaywall)
                    .navigationTitle("Templates")
                    .navigationBarTitleDisplayMode(.inline)
                    .mailAIScreenTrailingToolbar(showSettingsSheet: $showSettings)
            }
            .tabItem {
                Label("Templates", systemImage: "doc.text")
            }
            .tag(MailAITab.templates)

            NavigationView {
                HumanWriteExperience(showPaywall: $showPaywall)
                    .navigationTitle("Human Write")
                    .navigationBarTitleDisplayMode(.inline)
                    .mailAIScreenTrailingToolbar(showSettingsSheet: $showSettings)
            }
            .tabItem {
                Label("Human", systemImage: "person.crop.circle")
            }
            .tag(MailAITab.human)
        }
        .tint(AppTheme.accent)
        .fullScreenCover(isPresented: $showSettings) {
            SettingsView(showPaywall: $showPaywall) {
                showSettings = false
            }
        }
        .fullScreenCover(isPresented: $showPaywall) {
            PaywallView(close: { showPaywall = false })
        }
    }
}

// MARK: - Email generator screen

private struct EmailGeneratorExperience: View {
    @Binding var showPaywall: Bool
    private let seedCategory: EmailCategory?
    private let seedPurpose: String
    private let writeCardBorder = AppTheme.border
    private let writeCardFill = AppTheme.cardFill

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var subscription: SubscriptionManager
    @EnvironmentObject private var historyStore: EmailHistoryStore
    @StateObject private var viewModel = EmailGeneratorViewModel()
    @State private var didApplyTemplateSeed = false
    @State private var showStylePicker = false

    init(showPaywall: Binding<Bool>, seedCategory: EmailCategory? = nil, seedPurpose: String = "") {
        _showPaywall = showPaywall
        self.seedCategory = seedCategory
        self.seedPurpose = seedPurpose
    }

    private var canSubmitPurpose: Bool {
        !viewModel.purpose.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                PremiumUpsellBanner(isSubscribed: subscription.isSubscribed) {
                    showPaywall = true
                }

                MailAIEditorCard(
                    iconName: "list.bullet.rectangle.fill",
                    title: "Instructions",
                    placeholder: "Describe what you want to write, or paste text to rework into an email…",
                    text: $viewModel.purpose,
                    minHeight: 180
                )

                writeSettingCard(label: "Language") {
                    Menu {
                        ForEach(SupportedLanguages.locales, id: \.code) { entry in
                            Button(entry.name) {
                                viewModel.languageCode = entry.code
                                appState.preferredLanguageISO = entry.code
                            }
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "globe")
                                .font(.title3.weight(.medium))
                                .foregroundStyle(Color.accentColor)
                            Text(localizedLanguage(for: viewModel.languageCode))
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(Color.primary)
                            Spacer()
                        }
                    }
                    .foregroundStyle(Color.primary)
                }

                HStack(spacing: 12) {
                    writeSettingCard(label: "Length") {
                        Menu {
                            ForEach(EmailLengthTier.allCases) { tier in
                                Button(tier.rawValue) {
                                    viewModel.length = tier
                                }
                            }
                        } label: {
                            HStack(spacing: 10) {
                                Text("AA")
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(Color.accentColor)
                                Text(viewModel.length.rawValue)
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(Color.primary)
                                Spacer()
                            }
                        }
                        .foregroundStyle(Color.primary)
                    }

                    writeSettingCard(label: "Style") {
                        Button {
                            showStylePicker = true
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "sparkles")
                                    .font(.title3.weight(.medium))
                                    .foregroundStyle(Color.accentColor)
                                Text(viewModel.tone.rawValue)
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(Color.primary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.72)
                                    .allowsTightening(true)
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.primary)
                    }
                }

                if !subscription.isSubscribed {
                    if let remaining = UsageManager().remainingFreeGenerations(isSubscribed: false) {
                        Text("\(remaining) free generations remaining today.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                Button(action: regenerate) {
                    Label(viewModel.isGenerating ? "Generating…" : "Write Message",
                          systemImage: "sparkles")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(viewModel.isGenerating || !canSubmitPurpose ? Color.secondary : Color.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                }
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(viewModel.isGenerating || !canSubmitPurpose
                              ? Color(UIColor.tertiarySystemFill)
                              : Color.accentColor)
                )
                .disabled(viewModel.isGenerating || !canSubmitPurpose)

                if let err = viewModel.errorMessage {
                    Text(err).foregroundStyle(Color.red).font(.footnote)
                }

                resultSection()
            }
            .padding()
        }
        .mailAIDefaultScreenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .keyboard) {
                Button("Dismiss keyboard") {
                    dismissKeyboardGlobally()
                }
            }
        }
        .onAppear {
            guard !didApplyTemplateSeed else { return }
            didApplyTemplateSeed = true
            if let seedCategory {
                viewModel.category = seedCategory
            }
            if !seedPurpose.isEmpty {
                viewModel.purpose = seedPurpose
            }
        }
        .sheet(isPresented: $showStylePicker) {
            StyleSelectionSheet(
                tone: $viewModel.tone,
                responseFormat: $viewModel.responseFormat,
                emojiPreference: $viewModel.emojiPreference,
                isSubscribed: subscription.isSubscribed,
                onUpgrade: { showPaywall = true }
            )
        }
    }

    @ViewBuilder
    private func writeSettingCard<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(label.uppercased())
                .font(.caption.weight(.semibold))
                .tracking(1.7)
                .foregroundStyle(Color.secondary)
            content()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(writeCardFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(writeCardBorder, lineWidth: 1.1)
        )
    }

    private func localizedLanguage(for code: String) -> String {
        SupportedLanguages.locales.first(where: { $0.code == code })?.name ?? code
    }

    @ViewBuilder private func resultSection() -> some View {
        if viewModel.isGenerating, viewModel.combinedOutput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            HStack {
                StreamingDots()
                Text("Crafting thoughtful copy…")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16).fill(.thinMaterial))
        }

        let bodyText = viewModel.bodyResult.isEmpty ? viewModel.combinedOutput : viewModel.bodyResult
        if !bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            VStack(spacing: 12) {
                if !viewModel.subjectLineResult.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Suggested subject").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                        Text(viewModel.subjectLineResult)
                            .font(.title3.bold())
                            .textSelection(.enabled)
                    }
                }

                MarkdownStyledOutput(markdown: bodyText)

                EmailOutputAccessory(
                    text: stitchedOutput(subject: viewModel.subjectLineResult, body: bodyText),
                    onRegenerate: regenerate
                ) {
                    viewModel.save(store: historyStore)
                }
                .opacity(viewModel.isGenerating ? 0.55 : 1)
                .disabled(viewModel.isGenerating)
            }
        }
    }

    private func regenerate() {
        viewModel.generate(appState: appState, isSubscribed: subscription.isSubscribed)
    }

    private func stitchedOutput(subject: String, body: String) -> String {
        if subject.isEmpty { return body }
        return "SUBJECT: \(subject)\n\n\(body)"
    }
}

private struct StyleSelectionSheet: View {
    @Binding var tone: GeneratorTone
    @Binding var responseFormat: ResponseFormat
    @Binding var emojiPreference: EmojiPreference
    let isSubscribed: Bool
    let onUpgrade: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draftTone: GeneratorTone
    @State private var draftResponseFormat: ResponseFormat
    @State private var draftEmojiPreference: EmojiPreference

    init(
        tone: Binding<GeneratorTone>,
        responseFormat: Binding<ResponseFormat>,
        emojiPreference: Binding<EmojiPreference>,
        isSubscribed: Bool,
        onUpgrade: @escaping () -> Void
    ) {
        _tone = tone
        _responseFormat = responseFormat
        _emojiPreference = emojiPreference
        self.isSubscribed = isSubscribed
        self.onUpgrade = onUpgrade
        _draftTone = State(initialValue: tone.wrappedValue)
        _draftResponseFormat = State(initialValue: responseFormat.wrappedValue)
        _draftEmojiPreference = State(initialValue: emojiPreference.wrappedValue)
    }

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Response Format")
                        .font(.title3.weight(.semibold))

                    HStack(spacing: 10) {
                        ForEach(ResponseFormat.allCases) { format in
                            formatChip(format)
                        }
                    }

                    Text("Tone")
                        .font(.title3.weight(.semibold))
                        .padding(.top, 2)

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(GeneratorTone.allCases) { item in
                            toneCard(item)
                        }
                    }

                    Text("Emoji")
                        .font(.title3.weight(.semibold))
                        .padding(.top, 4)

                    HStack(spacing: 12) {
                        emojiChip(.noEmoji, icon: "xmark.circle.fill")
                        emojiChip(.useEmoji, icon: "hand.thumbsup.fill")
                    }
                }
                .padding()
            }
            .background(MailAIDesign.groupedBackground.ignoresSafeArea())
            .navigationTitle("Select Style")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if #available(iOS 16.0, *) {
                        Button("Save") {
                            tone = draftTone
                            responseFormat = draftResponseFormat
                            emojiPreference = draftEmojiPreference
                            dismiss()
                        }
                        .fontWeight(.semibold)
                    } else {
                        Button("Save") {
                            tone = draftTone
                            responseFormat = draftResponseFormat
                            emojiPreference = draftEmojiPreference
                            dismiss()
                        }
                    }
                }
            }
        }
    }

    private func formatChip(_ format: ResponseFormat) -> some View {
        let selected = draftResponseFormat == format
        return Button {
            draftResponseFormat = format
        } label: {
            HStack(spacing: 8) {
                Image(systemName: format.iconName)
                Text(format.rawValue)
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(selected ? Color.accentColor : Color(UIColor.systemBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(selected ? Color.accentColor : Color.clear, lineWidth: 1)
            )
            .foregroundStyle(selected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }

    private func toneCard(_ item: GeneratorTone) -> some View {
        let selected = draftTone == item
        let gated = item.requiresPro && !isSubscribed
        return Button {
            if gated {
                onUpgrade()
                return
            }
            draftTone = item
        } label: {
            VStack(spacing: 10) {
                Image(systemName: item.iconName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(selected ? Color.white : Color.accentColor)
                    .frame(width: 38, height: 38)
                    .background(
                        Circle()
                            .fill(selected ? Color.white.opacity(0.22) : Color.accentColor.opacity(0.12))
                    )
                Text(item.rawValue)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if gated {
                    Text("Pro")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.black.opacity(selected ? 0.15 : 0.06))
                        )
                }
            }
            .frame(maxWidth: .infinity, minHeight: 98)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(selected ? Color.accentColor : Color(UIColor.systemBackground))
            )
            .foregroundStyle(selected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }

    private func emojiChip(_ choice: EmojiPreference, icon: String) -> some View {
        let selected = draftEmojiPreference == choice
        return Button {
            draftEmojiPreference = choice
        } label: {
            HStack(spacing: 8) {
                Image(systemName: icon)
                Text(choice.rawValue)
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(selected ? Color.accentColor : Color(UIColor.systemBackground))
            )
            .foregroundStyle(selected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }
}

private extension ResponseFormat {
    var iconName: String {
        switch self {
        case .email: return "envelope"
        case .chat: return "bubble.left.fill"
        case .markdown: return "doc.text.fill"
        }
    }
}

private extension GeneratorTone {
    var iconName: String {
        switch self {
        case .auto: return "wand.and.stars.inverse"
        case .professional: return "person.crop.circle.badge.checkmark"
        case .friendly: return "face.smiling"
        case .concise: return "bolt.fill"
        case .persuasive: return "megaphone.fill"
        case .inspirational: return "lightbulb.fill"
        case .empathetic: return "heart.fill"
        case .cooperative: return "hand.raised.fill"
        case .critical: return "eye.fill"
        case .positive: return "sun.max.fill"
        case .worried: return "exclamationmark.triangle.fill"
        case .surprised: return "sparkle.magnifyingglass"
        case .optimistic: return "hands.clap.fill"
        case .polite: return "hand.wave.fill"
        case .assertive: return "hand.raised.slash.fill"
        }
    }
}

// MARK: - Smart Reply

private struct SmartReplyExperience: View {
    @Binding var showPaywall: Bool
    private let writeCardBorder = AppTheme.border
    private let writeCardFill = AppTheme.cardFill
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var subscription: SubscriptionManager
    @EnvironmentObject private var historyStore: EmailHistoryStore
    @StateObject private var viewModel = SmartReplyViewModel()
    @State private var showStylePicker = false

    private var hasMail: Bool {
        !viewModel.incomingEmail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PremiumUpsellBanner(isSubscribed: subscription.isSubscribed) {
                    showPaywall = true
                }

                MailAIEditorCard(
                    iconName: "envelope.open.fill",
                    title: "Original Email",
                    placeholder: "Paste the email you want to reply to here…",
                    text: $viewModel.incomingEmail,
                    minHeight: 160
                )

                MailAIEditorCard(
                    iconName: "scope",
                    title: "Reply Goal",
                    placeholder: "e.g. Agree to meeting, but ask for later time",
                    text: $viewModel.replyGoal,
                    minHeight: 120
                )

                writeSettingCard(label: "Language") {
                    Menu {
                        ForEach(SupportedLanguages.locales, id: \.code) { entry in
                            Button(entry.name) {
                                viewModel.languageCode = entry.code
                                appState.preferredLanguageISO = entry.code
                            }
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "globe")
                                .font(.title3.weight(.medium))
                                .foregroundStyle(Color.accentColor)
                            Text(localizedLanguage(for: viewModel.languageCode))
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(Color.primary)
                            Spacer()
                        }
                    }
                    .foregroundStyle(Color.primary)
                }

                HStack(spacing: 12) {
                    writeSettingCard(label: "Length") {
                        Menu {
                            ForEach(EmailLengthTier.allCases) { tier in
                                Button(tier.rawValue) {
                                    viewModel.length = tier
                                }
                            }
                        } label: {
                            HStack(spacing: 10) {
                                Text("AA")
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(Color.accentColor)
                                Text(viewModel.length.rawValue)
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(Color.primary)
                                Spacer()
                            }
                        }
                        .foregroundStyle(Color.primary)
                    }

                    writeSettingCard(label: "Style") {
                        Button {
                            showStylePicker = true
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "sparkles")
                                    .font(.title3.weight(.medium))
                                    .foregroundStyle(Color.accentColor)
                                Text(viewModel.tone.rawValue)
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(Color.primary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.72)
                                    .allowsTightening(true)
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.primary)
                    }
                }

                Button {
                    viewModel.composeReplies(appState: appState, isSubscribed: subscription.isSubscribed)
                } label: {
                    Label(viewModel.isGenerating ? "Crafting drafts…" : "Write a Reply",
                          systemImage: "sparkles")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(viewModel.isGenerating || !hasMail ? Color.secondary : Color.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                }
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(viewModel.isGenerating || !hasMail
                              ? Color(UIColor.tertiarySystemFill)
                              : Color.accentColor)
                )
                .disabled(viewModel.isGenerating || !hasMail)

                if let err = viewModel.errorMessage {
                    Text(err).foregroundStyle(Color.red).font(.footnote)
                }

                if viewModel.isGenerating, viewModel.outputAll.isEmpty {
                    HStack {
                        StreamingDots()
                        Text("Balancing diplomacy + clarity").foregroundStyle(.secondary)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16).fill(.thinMaterial))
                }

                if !viewModel.outputAll.isEmpty {
                    MarkdownStyledOutput(markdown: viewModel.outputAll)
                    EmailOutputAccessory(text: viewModel.outputAll,
                                         onRegenerate: {
                                             viewModel.composeReplies(appState: appState,
                                                                      isSubscribed: subscription.isSubscribed)
                                         }) {
                        viewModel.save(store: historyStore)
                    }
                }
            }
            .padding()
        }
        .mailAIDefaultScreenBackground()
        .toolbar {
            ToolbarItem(placement: .keyboard) {
                Button("Dismiss keyboard") {
                    dismissKeyboardGlobally()
                }
            }
        }
        .onAppear {
            if viewModel.languageCode != appState.preferredLanguageISO {
                viewModel.languageCode = appState.preferredLanguageISO
            }
        }
        .sheet(isPresented: $showStylePicker) {
            StyleSelectionSheet(
                tone: $viewModel.tone,
                responseFormat: $viewModel.responseFormat,
                emojiPreference: $viewModel.emojiPreference,
                isSubscribed: subscription.isSubscribed,
                onUpgrade: { showPaywall = true }
            )
        }
    }

    @ViewBuilder
    private func writeSettingCard<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(label.uppercased())
                .font(.caption.weight(.semibold))
                .tracking(1.7)
                .foregroundStyle(Color.secondary)
            content()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(writeCardFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(writeCardBorder, lineWidth: 1.1)
        )
    }

    private func localizedLanguage(for code: String) -> String {
        SupportedLanguages.locales.first(where: { $0.code == code })?.name ?? code
    }
}

// MARK: - Grammar tab

private struct GrammarExperience: View {
    @Binding var showPaywall: Bool
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var subscription: SubscriptionManager
    @EnvironmentObject private var historyStore: EmailHistoryStore
    @StateObject private var viewModel = ProofreaderViewModel()

    private var canRun: Bool {
        !viewModel.composition.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                PremiumUpsellBanner(isSubscribed: subscription.isSubscribed) {
                    showPaywall = true
                }

                MailAIEditorCard(
                    iconName: "doc.text.magnifyingglass",
                    title: "Text to Check",
                    placeholder: "Paste or type the text you want to check here…",
                    text: $viewModel.composition,
                    minHeight: 200
                )

                Button {
                    viewModel.proofread(appState: appState, isSubscribed: subscription.isSubscribed)
                } label: {
                    Label(viewModel.isGenerating ? "Checking…" : "Check Grammar & Tone",
                          systemImage: "checkmark.circle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.isGenerating || !canRun)

                if let err = viewModel.errorMessage {
                    Text(err).foregroundStyle(Color.red).font(.footnote)
                }

                if viewModel.isGenerating, viewModel.auditedCopy.isEmpty {
                    HStack {
                        StreamingDots()
                        Text("Scanning phrasing").foregroundStyle(.secondary)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16).fill(.thinMaterial))
                }

                if !viewModel.auditedCopy.isEmpty {
                    MarkdownStyledOutput(markdown: viewModel.auditedCopy)
                    EmailOutputAccessory(text: viewModel.auditedCopy,
                                         onRegenerate: {
                                             viewModel.proofread(appState: appState,
                                                                   isSubscribed: subscription.isSubscribed)
                                         }) {
                        viewModel.save(store: historyStore)
                    }
                }
            }
            .padding()
        }
        .mailAIDefaultScreenBackground()
        .toolbar {
            ToolbarItem(placement: .keyboard) {
                Button("Dismiss keyboard") {
                    dismissKeyboardGlobally()
                }
            }
        }
    }
}

// MARK: - Human Write

private struct HumanWriteExperience: View {
    @Binding var showPaywall: Bool
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var subscription: SubscriptionManager
    @EnvironmentObject private var historyStore: EmailHistoryStore
    @StateObject private var viewModel = HumanizeViewModel()

    private var canRun: Bool {
        !viewModel.source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                PremiumUpsellBanner(isSubscribed: subscription.isSubscribed) {
                    showPaywall = true
                }

                MailAIEditorCard(
                    iconName: "line.horizontal.3",
                    title: "Original Text",
                    placeholder: "Paste or type the text you want to convert to human-written style…",
                    text: $viewModel.source,
                    minHeight: 200
                )

                Button {
                    viewModel.humanize(appState: appState, isSubscribed: subscription.isSubscribed)
                } label: {
                    Label(viewModel.isGenerating ? "Converting…" : "Convert to Human Write",
                          systemImage: "sparkles")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.isGenerating || !canRun)

                if let err = viewModel.errorMessage {
                    Text(err).foregroundStyle(Color.red).font(.footnote)
                }

                if viewModel.isGenerating, viewModel.result.isEmpty {
                    HStack {
                        StreamingDots()
                        Text("Relaxing stiffness").foregroundStyle(.secondary)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16).fill(.thinMaterial))
                }

                if !viewModel.result.isEmpty {
                    MarkdownStyledOutput(markdown: viewModel.result)
                    EmailOutputAccessory(text: viewModel.result,
                                         onRegenerate: {
                                             viewModel.humanize(appState: appState,
                                                                  isSubscribed: subscription.isSubscribed)
                                         }) {
                        viewModel.save(store: historyStore)
                    }
                }
            }
            .padding()
        }
        .mailAIDefaultScreenBackground()
        .toolbar {
            ToolbarItem(placement: .keyboard) {
                Button("Dismiss keyboard") {
                    dismissKeyboardGlobally()
                }
            }
        }
    }
}

// MARK: - Templates browser

private struct TemplateBrowserRowModel: Identifiable {
    struct Row: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let prompt: String
        let category: EmailCategory
        let symbolName: String
        let symbolTint: Color
    }

    let id = UUID()
    let headline: String
    let rows: [Row]

    func filteredRows(matching lowered: String) -> [Row] {
        guard !lowered.isEmpty else { return rows }
        if headline.lowercased().contains(lowered) { return rows }
        return rows.filter { row in
            row.title.lowercased().contains(lowered)
                || row.subtitle.lowercased().contains(lowered)
                || row.prompt.lowercased().contains(lowered)
        }
    }
}

private struct TemplatesLibraryView: View {
    @Binding var showPaywall: Bool
    @EnvironmentObject private var subscription: SubscriptionManager
    @State private var searchText = ""
    @State private var catalog: [TemplateBrowserRowModel] = TemplateCatalogLoader.load()

    private var trimmedSearch: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var filteredCatalog: [TemplateBrowserRowModel] {
        guard !trimmedSearch.isEmpty else { return catalog }
        return catalog.compactMap { bucket in
            let rows = bucket.filteredRows(matching: trimmedSearch)
            guard !rows.isEmpty else { return nil }
            return TemplateBrowserRowModel(
                headline: bucket.headline,
                rows: rows
            )
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.title3.weight(.medium))
                        .foregroundStyle(AppTheme.textSecondary)

                    TextField("Search templates...", text: $searchText)
                        .font(.title3)
                        .foregroundStyle(MailAIDesign.navyText)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(AppTheme.bgSecondary)
                )

                PremiumUpsellBanner(isSubscribed: subscription.isSubscribed) {
                    showPaywall = true
                }

                LazyVStack(alignment: .leading, spacing: 26) {
                    ForEach(filteredCatalog) { bucket in
                        VStack(alignment: .leading, spacing: 12) {
                            Text(bucket.headline)
                                .font(.headline)
                                .foregroundStyle(MailAIDesign.navyText)

                            ForEach(bucket.rows) { row in
                                NavigationLink {
                                    EmailGeneratorExperience(
                                        showPaywall: $showPaywall,
                                        seedCategory: row.category,
                                        seedPurpose: row.prompt
                                    )
                                        .navigationTitle(row.title)
                                } label: {
                                    TemplatesRowChrome(row: row)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                }
            }
            .padding()
        }
        .mailAIDefaultScreenBackground()
    }

}

private struct TemplateCatalogPayload: Decodable {
    let sections: [TemplateCatalogSection]
}

private struct TemplateCatalogSection: Decodable {
    let sectionTitle: String
    let templates: [TemplateCatalogTemplate]

    private enum CodingKeys: String, CodingKey {
        case sectionTitle = "section_title"
        case templates
    }
}

private struct TemplateCatalogTemplate: Decodable {
    let title: String
    let subtitle: String
    let prompt: String
}

private enum TemplateCatalogLoader {
    static func load() -> [TemplateBrowserRowModel] {
        guard let url = Bundle.main.url(forResource: "EmailTemplates", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let payload = try? JSONDecoder().decode(TemplateCatalogPayload.self, from: data) else {
            return []
        }

        return payload.sections.map { section in
            let style = styleForSection(section.sectionTitle)
            return TemplateBrowserRowModel(
                headline: section.sectionTitle,
                rows: section.templates.map { template in
                    .init(
                        title: template.title,
                        subtitle: template.subtitle,
                        prompt: template.prompt,
                        category: style.category,
                        symbolName: style.symbolName,
                        symbolTint: style.symbolTint
                    )
                }
            )
        }
    }

    private static func styleForSection(_ title: String) -> (symbolName: String, symbolTint: Color, category: EmailCategory) {
        let lowered = title.lowercased()
        if lowered.contains("business") || lowered.contains("work") {
            return ("briefcase.fill", .blue, .internalUpdate)
        }
        if lowered.contains("sales") || lowered.contains("marketing") {
            return ("megaphone.fill", .orange, .salesPitch)
        }
        if lowered.contains("career") {
            return ("person.crop.circle.badge.checkmark", .purple, .jobApplication)
        }
        if lowered.contains("support") {
            return ("lifepreserver", .cyan, .customerSupport)
        }
        if lowered.contains("personal") {
            return ("heart.fill", .pink, .thankYou)
        }
        return ("envelope.fill", Color.accentColor, .coldOutreach)
    }
}

private struct TemplatesRowChrome: View {
    let row: TemplateBrowserRowModel.Row

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(row.symbolTint.opacity(0.22))
                    .frame(width: 46, height: 46)

                Image(systemName: row.symbolName)
                    .foregroundStyle(row.symbolTint)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(row.title)
                    .font(.headline)
                    .foregroundStyle(MailAIDesign.navyText)

                Text(row.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .foregroundStyle(Color.secondary.opacity(0.85))
                .font(.footnote.weight(.semibold))
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(UIColor.systemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.secondary.opacity(0.18), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 3)
    }
}

// MARK: - Settings

struct SettingsView: View {
    @Binding var showPaywall: Bool
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var subscription: SubscriptionManager
    let onClose: () -> Void
    @State private var showModelPicker = false

    var body: some View {
        ZStack(alignment: .top) {
            AppTheme.bgPrimary.ignoresSafeArea()

            VStack(spacing: 0) {
                settingsHeader
                Divider().overlay(AppTheme.divider)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        SettingsSectionCard(icon: "person.fill", iconTint: AppTheme.accent, title: "My Profile") {
                            settingsChevronRow(
                                title: "Tap to set up your profile",
                                subtitle: "Name, Email, Preferences",
                                value: nil
                            )
                        }

                        SettingsSectionCard(icon: "brain.head.profile", iconTint: AppTheme.accent, title: "AI Model") {
                            Button {
                                showModelPicker = true
                            } label: {
                                settingsChevronRow(
                                    title: "Current Model",
                                    subtitle: nil,
                                    value: appState.preferredModelName
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        SettingsSectionCard(icon: "paintbrush.fill", iconTint: AppTheme.accent, title: "Theme") {
                            HStack(spacing: 12) {
                                Image(systemName: appState.useDarkMode ? "moon.fill" : "sun.max.fill")
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(appState.useDarkMode ? Color.yellow : Color.orange)
                                    .frame(width: 28)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Dark Mode")
                                        .font(.title3.weight(.semibold))
                                        .foregroundStyle(MailAIDesign.navyText)
                                    Text("Switch between light and dark themes")
                                        .font(.subheadline)
                                        .foregroundStyle(AppTheme.textSecondary)
                                }

                                Spacer()

                                Toggle(
                                    "",
                                    isOn: Binding(
                                        get: { appState.useDarkMode },
                                        set: { appState.setDarkModeEnabled($0) }
                                    )
                                )
                                    .labelsHidden()
                            }
                            .padding(.vertical, 4)
                        }

                        SettingsSectionCard(icon: "globe", iconTint: AppTheme.accent, title: "Language") {
                            Menu {
                                ForEach(SupportedLanguages.locales, id: \.code) { entry in
                                    Button(entry.name) {
                                        appState.preferredLanguageISO = entry.code
                                    }
                                }
                            } label: {
                                settingsChevronRow(
                                    title: "Current Language",
                                    subtitle: nil,
                                    value: SupportedLanguages.locales.first(where: { $0.code == appState.preferredLanguageISO })?.name ?? "English"
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        SettingsSectionCard(icon: "crown.fill", iconTint: AppTheme.accent, title: "Subscription") {
                            Button {
                                showPaywall = true
                            } label: {
                                settingsChevronRow(
                                    title: subscription.isSubscribed ? "Manage Premium" : "Upgrade to Premium",
                                    subtitle: "Unlock all features and unlimited emails",
                                    value: nil
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        SettingsSectionCard(icon: "star.fill", iconTint: AppTheme.accent, title: "Actions") {
                            VStack(spacing: 0) {
                                SettingsActionRow(icon: "envelope.fill", iconTint: .blue, title: "Send Email in App")
                                SettingsActionRow(icon: "questionmark.circle.fill", iconTint: .green, title: "Support")
                                SettingsActionRow(icon: "star.fill", iconTint: .yellow, title: "Rate Us")
                                SettingsActionRow(icon: "square.and.arrow.up.fill", iconTint: .mint, title: "Share App")
                                SettingsActionRow(icon: "exclamationmark.circle.fill", iconTint: .orange, title: "Help & Support", showDivider: false)
                            }
                        }

                        SettingsSectionCard(icon: "info.circle.fill", iconTint: AppTheme.accent, title: "About") {
                            HStack {
                                Text("App Version")
                                    .font(.title3.weight(.medium))
                                    .foregroundStyle(MailAIDesign.navyText)
                                Spacer()
                                Text(Bundle.main.appVersionString)
                                    .font(.title3.weight(.regular))
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .padding(.bottom, 24)
                }
            }
        }
        .preferredColorScheme(appState.useDarkMode ? .dark : .light)
        .sheet(isPresented: $showModelPicker) {
            ModelSelectionSheet(
                selectedModelName: $appState.preferredModelName,
                isSubscribed: subscription.isSubscribed
            ) { selected in
                appState.preferredAIProvider = selected.provider
                if selected.requiresPremium && !subscription.isSubscribed {
                    showPaywall = true
                }
            }
        }
    }

    private var settingsHeader: some View {
        HStack {
            Button(action: onClose) {
                Image(systemName: "chevron.left")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(MailAIDesign.navyText)
                    .frame(width: 44, height: 44)
                    .background(
                        Circle()
                            .fill(AppTheme.bgSecondary)
                            .overlay(Circle().strokeBorder(AppTheme.divider, lineWidth: 1))
                    )
            }
            .buttonStyle(.plain)

            Spacer()

            Text("Settings")
                .font(.headline.weight(.bold))
                .foregroundStyle(MailAIDesign.navyText)

            Spacer()

            Color.clear
                .frame(width: 44, height: 44)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 12)
    }

    private func settingsChevronRow(title: String, subtitle: String?, value: String?) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(MailAIDesign.navyText)
                if let subtitle {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            Spacer()
            if let value {
                Text(value)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
            }
            Image(systemName: "chevron.right")
                .font(.headline.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
        }
        .padding(.vertical, 4)
    }
}

private struct SettingsSectionCard<Content: View>: View {
    let icon: String
    let iconTint: Color
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(iconTint)
                Text(title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(MailAIDesign.navyText)
            }

            Divider().overlay(AppTheme.divider)
            content
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AppTheme.bgSecondary)
        )
    }
}

private struct SettingsActionRow: View {
    let icon: String
    let iconTint: Color
    let title: String
    var showDivider = true

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(iconTint)
                    .frame(width: 28)
                Text(title)
                    .font(.headline.weight(.medium))
                    .foregroundStyle(MailAIDesign.navyText)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .padding(.vertical, 10)
            if showDivider {
                Divider().overlay(AppTheme.divider)
            }
        }
    }
}

private enum AIModelOption: String, CaseIterable, Identifiable {
    case gpt4 = "GPT-4"
    case gpt35 = "GPT-3.5"
    case claude = "Claude"
    case gemini = "Gemini"

    var id: String { rawValue }

    var provider: AIProvider {
        switch self {
        case .gpt4, .gpt35, .gemini: return .openAI
        case .claude: return .anthropic
        }
    }

    var requiresPremium: Bool {
        self == .claude || self == .gemini
    }
}

private struct ModelSelectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedModelName: String
    let isSubscribed: Bool
    let onSelect: (AIModelOption) -> Void

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                ForEach(AIModelOption.allCases) { option in
                    let selected = option.rawValue == selectedModelName
                    Button {
                        if option.requiresPremium && !isSubscribed {
                            onSelect(option)
                            return
                        }
                        selectedModelName = option.rawValue
                        onSelect(option)
                    } label: {
                        HStack {
                            Text(option.rawValue)
                                .font(.headline.weight(.semibold))
                                .foregroundStyle(selected ? MailAIDesign.navyText : AppTheme.textSecondary)
                            Spacer()
                            if option.requiresPremium {
                                Image(systemName: "lock.fill")
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(selected ? AppTheme.cardFill : Color.clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(selected ? AppTheme.border : Color.clear, lineWidth: 1.5)
                        )
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 14)
                    .padding(.top, 10)
                }
                Spacer(minLength: 0)
            }
            .background(AppTheme.bgPrimary.ignoresSafeArea())
            .navigationTitle("Select AI Model")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    if #available(iOS 16.0, *) {
                        Button("Done") {
                            dismiss()
                        }
                        .fontWeight(.semibold)
                    } else {
                        Button("Done") {
                            dismiss()
                        }
                    }
                }
            }
        }
    }
}

private extension Bundle {
    var appVersionString: String {
        let version = infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}

// MARK: - Paywall

struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var subscription: SubscriptionManager
    var close: () -> Void
    @State private var selectedPlanID = ""
    @State private var isPurchasing = false

    init(close: @escaping () -> Void = {}) {
        self.close = close
    }

    var body: some View {
        ZStack {
            MailAIDesign.groupedBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button(action: finish) {
                        Image(systemName: "xmark")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(Color.white)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(Color.black.opacity(0.78)))
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 10)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 24) {
                        VStack(spacing: 14) {
                            ZStack {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [
                                                Color(red: 33 / 255, green: 69 / 255, blue: 118 / 255),
                                                Color.accentColor,
                                            ],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 104, height: 104)
                                    .shadow(color: Color.accentColor.opacity(0.22), radius: 14, x: 0, y: 8)
                                Image(systemName: "envelope.fill")
                                    .font(.system(size: 43, weight: .bold))
                                    .foregroundStyle(.white)
                            }

                            Text("Email Writer AI")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(MailAIDesign.navyText)

                            Text("Transform your email writing with AI")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)

                        VStack(alignment: .leading, spacing: 14) {
                            Text("Why Choose Email Writer AI?")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(MailAIDesign.navyText)

                            ForEach(PaywallFeature.samples) { item in
                                PaywallFeatureCard(feature: item)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        VStack(alignment: .leading, spacing: 14) {
                            Text("Choose Your Plan")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(MailAIDesign.navyText)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 14) {
                                    ForEach(planCards) { plan in
                                        PlanCardView(plan: plan, isSelected: selectedPlanID == plan.id)
                                            .onTapGesture { selectedPlanID = plan.id }
                                    }
                                }
                                .padding(.horizontal, 2)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 24)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    Button {
                        Task {
                            await purchaseSelectedPlan()
                        }
                    } label: {
                        HStack(spacing: 10) {
                            if isPurchasing {
                                ProgressView()
                                    .progressViewStyle(.circular)
                                    .tint(.white)
                            } else {
                                Image(systemName: "arrow.right.circle.fill")
                            }
                            Text(isPurchasing ? "Processing…" : "Continue with \(selectedPlanTitle)")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color(red: 30 / 255, green: 66 / 255, blue: 115 / 255),
                                            Color.accentColor,
                                        ],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                        )
                    }
                    .disabled(isPurchasing)

                    Button("Maybe Later") {
                        finish()
                    }
                    .font(.headline.weight(.medium))
                    .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 8)
                .background(.ultraThinMaterial)
            }
        }
        .task {
            if subscription.products.isEmpty {
                await subscription.loadProducts()
            }
            if selectedPlanID.isEmpty {
                selectedPlanID = planCards.first?.id ?? ""
            }
        }
        .onChange(of: subscription.products.count) { _ in
            if selectedPlanID.isEmpty {
                selectedPlanID = planCards.first?.id ?? ""
            }
        }
    }

    private func finish() {
        dismiss()
        close()
    }

    private var planCards: [PaywallPlan] {
        let sortedProducts = subscription.products.sorted { $0.price < $1.price }
        if sortedProducts.isEmpty {
            return PaywallPlan.placeholder
        }

        var cards: [PaywallPlan] = sortedProducts.enumerated().map { index, product in
            let tierTitle: String
            let accent: Color
            let popular = index == min(1, sortedProducts.count - 1)
            switch index {
            case 0:
                tierTitle = "Basic"
                accent = Color.blue
            case 1:
                tierTitle = "Pro"
                accent = Color.accentColor
            default:
                tierTitle = "Premium"
                accent = Color.purple
            }

            return PaywallPlan(
                id: product.id,
                title: tierTitle,
                priceText: product.displayPrice,
                periodText: "/month",
                perks: perkList(for: tierTitle),
                accent: accent,
                isPopular: popular,
                product: product
            )
        }

        if cards.count == 1 {
            let proCard = PaywallPlan(
                id: "pro-style",
                title: "Pro",
                priceText: cards[0].priceText,
                periodText: cards[0].periodText,
                perks: perkList(for: "Pro"),
                accent: Color.accentColor,
                isPopular: true,
                product: cards[0].product
            )
            cards = [cards[0], proCard]
        }
        return cards
    }

    private var selectedPlanProduct: Product? {
        planCards.first(where: { $0.id == selectedPlanID })?.product
    }

    private var selectedPlanTitle: String {
        planCards.first(where: { $0.id == selectedPlanID })?.title ?? "Pro"
    }

    private func purchaseSelectedPlan() async {
        var product = selectedPlanProduct
        if product == nil {
            await subscription.loadProducts()
            if selectedPlanID.isEmpty {
                selectedPlanID = planCards.first?.id ?? ""
            }
            product = selectedPlanProduct
        }
        guard let product else { return }
        isPurchasing = true
        defer { isPurchasing = false }
        try? await subscription.purchase(product)
        if subscription.isSubscribed {
            finish()
        }
    }

    private func perkList(for title: String) -> [String] {
        switch title {
        case "Basic":
            return [
                "AI email writing",
                "Email reply generation",
                "Grammar & tone checking",
                "Email templates",
                "Email history",
            ]
        case "Premium":
            return [
                "Everything in Pro",
                "Multi-language support",
                "Advanced AI features",
                "24/7 priority support",
                "All premium templates",
            ]
        default:
            return [
                "Everything in Basic",
                "Unlimited emails per month",
                "Human-like writing conversion",
                "Customizable tone & style",
                "Unlimited email history",
                "Priority support",
            ]
        }
    }
}

private struct PaywallFeature: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let copy: String

    static let samples: [PaywallFeature] = [
        .init(icon: "sparkles", title: "AI-Powered Writing", copy: "Generate professional emails instantly with advanced AI technology."),
        .init(icon: "doc.text.fill", title: "Smart Templates", copy: "Access adaptable templates for common workplace scenarios."),
        .init(icon: "checkmark.shield.fill", title: "Grammar & Tone Check", copy: "Keep wording polished and aligned with your intent."),
        .init(icon: "bolt.fill", title: "Lightning Fast", copy: "Create polished drafts in seconds, not minutes."),
    ]
}

private struct PaywallFeatureCard: View {
    let feature: PaywallFeature

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.accentColor.opacity(0.13))
                    .frame(width: 60, height: 60)
                Image(systemName: feature.icon)
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(feature.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(MailAIDesign.navyText)
                Text(feature.copy)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(UIColor.systemBackground))
        )
    }
}

private struct PaywallPlan: Identifiable {
    let id: String
    let title: String
    let priceText: String
    let periodText: String
    let perks: [String]
    let accent: Color
    let isPopular: Bool
    let product: Product?

    static let placeholder: [PaywallPlan] = [
        PaywallPlan(
            id: "basic-placeholder",
            title: "Basic",
            priceText: "$4.99",
            periodText: "/month",
            perks: ["50 emails per month", "AI email writing", "Email reply generation", "Grammar & tone checking", "Email templates"],
            accent: .blue,
            isPopular: false,
            product: nil
        ),
        PaywallPlan(
            id: "pro-placeholder",
            title: "Pro",
            priceText: "$9.99",
            periodText: "/month",
            perks: ["Everything in Basic", "Unlimited emails per month", "Human-like writing conversion", "Customizable tone & style", "Unlimited email history"],
            accent: .accentColor,
            isPopular: true,
            product: nil
        ),
        PaywallPlan(
            id: "premium-placeholder",
            title: "Premium",
            priceText: "$19.99",
            periodText: "/month",
            perks: ["Everything in Pro", "Multi-language support", "Advanced AI features", "24/7 priority support", "All premium templates"],
            accent: .purple,
            isPopular: false,
            product: nil
        ),
    ]
}

private struct PlanCardView: View {
    let plan: PaywallPlan
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                Text(plan.title)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(MailAIDesign.navyText)
                Spacer()
                if plan.isPopular {
                    Text("POPULAR")
                        .font(.caption2.weight(.heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color(red: 27 / 255, green: 83 / 255, blue: 133 / 255))
                        )
                }
            }

            HStack(alignment: .lastTextBaseline, spacing: 4) {
                Text(plan.priceText)
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(plan.accent)
                Text(plan.periodText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 9) {
                ForEach(plan.perks, id: \.self) { perk in
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(plan.accent)
                        Text(perk)
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(Color.primary)
                    }
                }
            }
        }
        .padding(18)
        .frame(width: 330, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(UIColor.systemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(isSelected ? plan.accent : Color.secondary.opacity(0.14), lineWidth: isSelected ? 3 : 1)
        )
        .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 4)
    }
}

// MARK: - Onboarding

struct OnboardingView: View {
    let finish: () -> Void
    private let slides = [
        (symbol: "sparkles.square.filled.on.square",
         headline: "Mail that writes itself",
         blurb:
         """
         Guided flows produce cold outreach, customer care, recruiter notes, multilingual threads, thank-yous,\
          and nuanced replies on demand.
         """),
        (symbol: "arrowshape.turn.up.left.circle.fill",
         headline: "Three reply moods",
         blurb:
         """
         Formal, neutral, and friendly variations appear side-by-side with subject lines so you choose the diplomacy \
         calibration fast.
         """),
        (symbol: "lock.shield",
         headline: "Privacy anchored locally",
         blurb:
         """
         Messages stay encrypted in transit via provider APIs — on-device JSON vault + optional biometric lock keep \
          history on your handset.
         """)
    ]

    @State private var slideIndex = 0

    var body: some View {
        VStack(spacing: 26) {
            TabView(selection: $slideIndex) {
                ForEach(Array(slides.enumerated()), id: \.offset) { indexed in
                    VStack(spacing: 22) {
                        Image(systemName: indexed.element.symbol)
                            .symbolRenderingMode(.hierarchical)
                            .font(.system(size: 64))
                            .foregroundStyle(Color.accentColor)
                            .padding(.top, 54)

                        Text(indexed.element.headline)
                            .font(.title.bold())
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)

                        Text(indexed.element.blurb.trimmingCharacters(in: .whitespacesAndNewlines))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                            .padding(.horizontal, 34)

                        Spacer()
                    }
                    .tag(indexed.offset)
                }
            }
            .tabViewStyle(PageTabViewStyle(indexDisplayMode: .always))

            Button(slideIndex == slides.count - 1 ? "Start writing" : "Continue") {
                if slideIndex == slides.count - 1 {
                    finish()
                } else {
                    slideIndex += 1
                }
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, 42)
            .padding(.bottom, 42)
        }
    }
}

// MARK: - Keyboard helper

private func dismissKeyboardGlobally() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                    to: nil,
                                    from: nil,
                                    for: nil)
}
