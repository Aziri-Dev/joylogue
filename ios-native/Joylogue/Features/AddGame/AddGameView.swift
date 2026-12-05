import SwiftUI
import TipKit

/// "Add from a link" (`app/add.tsx`, plan §2.7): paste or type a link, resolve it on device, then
/// add the match, pick from candidates, or continue in Search with the title prefilled. Every
/// path keeps the link as the game's source.
struct AddGameView<ViewModel: AddGameViewModel>: View {
    @State private var viewModel: ViewModel
    let onOpenGame: (Game, URL) -> Void
    let onSearchFallback: (LinkSearchFallback) -> Void

    @FocusState private var isFieldFocused: Bool

    init(
        viewModel: ViewModel,
        onOpenGame: @escaping (Game, URL) -> Void,
        onSearchFallback: @escaping (LinkSearchFallback) -> Void
    ) {
        self.viewModel = viewModel
        self.onOpenGame = onOpenGame
        self.onSearchFallback = onSearchFallback
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(JLColor.background)
            .navigationTitle(Text(viewModel.title))
            .navigationBarTitleDisplayMode(.inline)
            .task {
                PasteLinkTip().invalidate(reason: .actionPerformed)
                if let fallback = await viewModel.start() { onSearchFallback(fallback) }
            }
            .hapticFeedback(viewModel.haptic)
            .accessibilityIdentifier(A11yID.AddGame.screen)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .input:
            AddGameLinkForm(
                link: $viewModel.link,
                error: viewModel.inputError,
                isFieldFocused: $isFieldFocused,
                onPaste: { viewModel.paste($0) },
                onFind: find
            )
        case .resolving(let sourceName):
            StateView(
                title: "Preparing your link",
                message: "Keeping \(sourceName) attached as the source",
                systemImage: "link.badge.plus",
                iconColor: JLColor.accent
            ) {
                ProgressView()
                    .accessibilityLabel(Text("Loading"))
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(A11yID.AddGame.resolving)
        case .failed(let error):
            StateView(title: error.title, message: error.message, systemImage: error.systemImage, iconColor: JLColor.warning) {
                VStack(spacing: JLSpacing.xSmall) {
                    if error.isRetryable {
                        Button("Retry", action: find)
                            .buttonStyle(.jlPrimary)
                            .accessibilityIdentifier(A11yID.StateView.retry)
                    }
                    tryAnotherLink
                }
            }
        case .result(let result):
            if let game = result.confirmed {
                confirmed(game, result: result)
            } else {
                candidates(result)
            }
        }
    }

    private func find() {
        isFieldFocused = false
        Task {
            if let fallback = await viewModel.resolve() { onSearchFallback(fallback) }
        }
    }

    private func confirmed(_ game: Game, result: AddGameResult) -> some View {
        ScrollView {
            VStack(spacing: JLSpacing.large) {
                if result.selected != nil, result.resolution.candidates.count > 1 {
                    Button {
                        viewModel.showCandidates()
                    } label: {
                        Label("Back to possible matches", systemImage: "chevron.backward")
                    }
                    .buttonStyle(.jlSecondary)
                    .accessibilityHint(Text("Returns to the list without clearing the shared link"))
                    .accessibilityIdentifier(A11yID.AddGame.back)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                LinkMatchCard(
                    game: game,
                    source: result.source,
                    isSaved: viewModel.savedGameIDs.contains(game.id),
                    isSaving: viewModel.savingGameID == game.id,
                    onAdd: { Task { await viewModel.add(game) } },
                    onOpenDetails: { onOpenGame(game, result.resolution.sourceURL) }
                )
                tryAnotherLink
            }
            .padding(JLSpacing.medium)
            .frame(maxWidth: JLLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier(A11yID.AddGame.result)
    }

    private func candidates(_ result: AddGameResult) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: JLSpacing.medium) {
                VStack(alignment: .leading, spacing: JLSpacing.xxSmall) {
                    Text("Choose the matching game")
                        .font(JLFont.title)
                        .foregroundStyle(JLColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    if let source = result.source {
                        LinkSourceLabel(source: source)
                    }
                }
                VStack(spacing: 0) {
                    ForEach(result.resolution.candidates.prefix(AddGameView.maxCandidates)) { game in
                        GameListRow(
                            game: game,
                            caption: caption(for: game),
                            namespace: nil,
                            identifier: A11yID.AddGame.candidate(game.id),
                            onOpen: { viewModel.choose(game) }
                        )
                        .accessibilityHint(Text("Shows this game to confirm it"))
                        .padding(.horizontal, JLSpacing.medium)
                        .padding(.vertical, JLSpacing.xxSmall)
                        if game.id != result.resolution.candidates.prefix(AddGameView.maxCandidates).last?.id {
                            Divider().overlay(JLColor.hairline).padding(.leading, JLSpacing.medium)
                        }
                    }
                }
                .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.medium, style: .continuous))
                VStack(spacing: JLSpacing.xxSmall) {
                    Button {
                        if let fallback = viewModel.searchInstead() { onSearchFallback(fallback) }
                    } label: {
                        Label("Search instead", systemImage: "magnifyingglass")
                    }
                    .buttonStyle(.jlSecondary)
                    .accessibilityHint(Text("Opens Search with the title from the link"))
                    .accessibilityIdentifier(A11yID.AddGame.searchInstead)
                    tryAnotherLink
                }
                .frame(maxWidth: .infinity)
            }
            .padding(JLSpacing.medium)
            .frame(maxWidth: JLLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier(A11yID.AddGame.result)
    }

    private static var maxCandidates: Int { 10 }

    private func caption(for game: Game) -> Text {
        let details = [
            game.releaseDate?.formatted(Date.FormatStyle(timeZone: .gmt).year()),
            game.platforms.prefix(2).formatted(.list(type: .and, width: .narrow)),
        ]
        .compactMap { $0 }
        .filter { !$0.isEmpty }
        .joined(separator: " · ")
        if viewModel.savedGameIDs.contains(game.id) {
            return details.isEmpty ? Text("In backlog") : Text("\(details) · \(Text("In backlog"))")
        }
        return Text(verbatim: details)
    }

    private var tryAnotherLink: some View {
        Button {
            viewModel.reset()
            isFieldFocused = true
        } label: {
            Label("Try another link", systemImage: "arrow.counterclockwise")
        }
        .buttonStyle(.jlSecondary)
        .accessibilityIdentifier(A11yID.AddGame.reset)
    }
}

/// The link field with the system Paste button, the validation message and "Find this game".
private struct AddGameLinkForm: View {
    @Binding var link: String
    let error: AddGameInputError?
    var isFieldFocused: FocusState<Bool>.Binding
    let onPaste: ([String]) -> Void
    let onFind: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: JLSpacing.large) {
                VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
                    Text("Paste a game link")
                        .font(JLFont.title)
                        .foregroundStyle(JLColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text("Joylogue finds the game from a YouTube, TikTok, Instagram or store link and keeps the link as its source.")
                        .font(JLFont.body)
                        .jlSecondaryText()
                }
                .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
                    field
                    if let error {
                        Label {
                            Text(error.message)
                        } icon: {
                            Image(systemName: "exclamationmark.circle")
                        }
                        .font(JLFont.caption)
                        .foregroundStyle(JLColor.danger)
                        .accessibilityIdentifier(A11yID.AddGame.error)
                    }
                }

                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: JLSpacing.xSmall))
                    : AnyLayout(HStackLayout(spacing: JLSpacing.xSmall))
                layout {
                    PasteButton(payloadType: String.self) { strings in
                        Task { @MainActor in onPaste(strings) }
                    }
                    .buttonBorderShape(.capsule)
                    // Large: the regular system PasteButton is 34 pt tall (< 44 pt).
                    .controlSize(.large)
                    .tint(JLColor.accent)
                    .accessibilityIdentifier(A11yID.AddGame.paste)

                    Button(action: onFind) {
                        Label("Find this game", systemImage: "arrow.right")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.jlPrimary)
                    .accessibilityLabel(Text("Find game from link"))
                    .accessibilityIdentifier(A11yID.AddGame.find)
                }
            }
            .padding(JLSpacing.medium)
            .frame(maxWidth: JLLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var field: some View {
        HStack(spacing: JLSpacing.xSmall) {
            Image(systemName: "link")
                .foregroundStyle(JLColor.textSecondary)
                .accessibilityHidden(true)
            TextField(text: $link, prompt: Text("Paste a link").foregroundStyle(JLColor.textSecondary)) {
                Text("Link")
            }
            .font(JLFont.body)
            .foregroundStyle(JLColor.textPrimary)
            .keyboardType(.URL)
            .textContentType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.go)
            .focused(isFieldFocused)
            .onSubmit(onFind)
            .accessibilityIdentifier(A11yID.AddGame.field)
        }
        .padding(.horizontal, JLSpacing.medium)
        .padding(.vertical, JLSpacing.xSmall)
        .frame(minHeight: JLLayout.minTouchTarget)
        // The text field itself is one line tall: the whole 44 pt box focuses it.
        .contentShape(.rect)
        .onTapGesture { isFieldFocused.wrappedValue = true }
        .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.medium, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: JLRadius.medium, style: .continuous)
                .strokeBorder(error == nil ? JLColor.controlBorder : JLColor.danger, lineWidth: 1)
        }
    }
}

#Preview("Input") {
    NavigationStack {
        AddGameView(viewModel: AddGameViewModelPreview(), onOpenGame: { _, _ in }, onSearchFallback: { _ in })
    }
}

#Preview("Matched") {
    NavigationStack {
        AddGameView(viewModel: AddGameViewModelPreview.matched, onOpenGame: { _, _ in }, onSearchFallback: { _ in })
    }
    .environment(\.imagePipeline, .disabled)
}

#Preview("Candidates, light") {
    NavigationStack {
        AddGameView(viewModel: AddGameViewModelPreview.candidates, onOpenGame: { _, _ in }, onSearchFallback: { _ in })
    }
    .environment(\.imagePipeline, .disabled)
    .preferredColorScheme(.light)
}

#Preview("Empty (invalid link)") {
    NavigationStack {
        AddGameView(viewModel: AddGameViewModelPreview(link: "not a link", inputError: .invalidLink), onOpenGame: { _, _ in }, onSearchFallback: { _ in })
    }
}

#Preview("Resolving") {
    NavigationStack {
        AddGameView(viewModel: AddGameViewModelPreview(phase: .resolving(sourceName: "YouTube")), onOpenGame: { _, _ in }, onSearchFallback: { _ in })
    }
}

#Preview("Error") {
    NavigationStack {
        AddGameView(viewModel: AddGameViewModelPreview(phase: .failed(.offline)), onOpenGame: { _, _ in }, onSearchFallback: { _ in })
    }
}

#Preview("AX5") {
    NavigationStack {
        AddGameView(viewModel: AddGameViewModelPreview.matched, onOpenGame: { _, _ in }, onSearchFallback: { _ in })
    }
    .environment(\.imagePipeline, .disabled)
    .dynamicTypeSize(.accessibility5)
}

#Preview("Input, AX5") {
    NavigationStack {
        AddGameView(viewModel: AddGameViewModelPreview(link: "https://youtu.be/91t0ha9x0AE"), onOpenGame: { _, _ in }, onSearchFallback: { _ in })
    }
    .dynamicTypeSize(.accessibility5)
}
