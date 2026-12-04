import SwiftUI

/// "Progress" sheet (`app/progress.tsx`): the arc and a Stepper. Reaching 100 asks
/// "Mark as completed?", then "Rate it?", which opens the rating sheet.
struct ProgressSheet<ViewModel: ProgressViewModel>: View {
    @State private var viewModel: ViewModel
    let onRate: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var detent: PresentationDetent = .large

    init(viewModel: ViewModel, onRate: @escaping () -> Void) {
        self.viewModel = viewModel
        self.onRate = onRate
    }

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(JLColor.background)
                .navigationTitle("Progress")
                .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large], selection: $detent)
        .presentationDragIndicator(.visible)
        .task { await viewModel.load() }
        .hapticFeedback(viewModel.haptic)
        .alert(Text("Mark as completed?"), isPresented: isPresenting(.markCompleted)) {
            Button("Not yet", role: .cancel) {}
            Button("Mark completed") {
                Task { await viewModel.markCompleted() }
            }
        } message: {
            Text("You have reached 100% progress.")
        }
        .alert(Text("Game completed"), isPresented: isPresenting(.rate)) {
            Button("Not now", role: .cancel) { dismiss() }
            Button("Rate game") { onRate() }
        } message: {
            Text("Would you like to rate it?")
        }
        .accessibilityIdentifier(A11yID.Progress.sheet)
    }

    private func isPresenting(_ prompt: ProgressPrompt) -> Binding<Bool> {
        Binding(
            get: { viewModel.prompt == prompt },
            set: { if !$0, viewModel.prompt == prompt { viewModel.prompt = nil } }
        )
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            ProgressView()
                .accessibilityLabel(Text("Loading"))
        case .empty:
            ErrorStateView(error: .notFound)
        case .failed(let error):
            ErrorStateView(error: error) {
                Task { await viewModel.load() }
            }
        case .loaded(let screen):
            loaded(screen)
        }
    }

    /// The tap alternative to dragging: ±5 %. At accessibility sizes the value sits above the
    /// buttons so neither is squeezed.
    private func stepper(_ screen: ProgressScreen) -> some View {
        let label = Text("\(screen.progress) percent")
            .font(JLFont.callout)
            .foregroundStyle(JLColor.textPrimary)
        let control = Stepper(value: Binding(
            get: { screen.progress },
            set: { value in Task { await viewModel.commit(value) } }
        ), in: 0...100, step: 5) {
            label
        }
        .disabled(viewModel.isSaving)
        .accessibilityLabel(Text("Game progress"))
        .accessibilityValue(Text("\(screen.progress) percent"))
        .accessibilityIdentifier(A11yID.Progress.stepper)
        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
                    label.accessibilityHidden(true)
                    control.labelsHidden()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                control
            }
        }
    }

    private func loaded(_ screen: ProgressScreen) -> some View {
        ScrollView {
            VStack(spacing: JLSpacing.large) {
                Text(screen.game.name)
                    .font(JLFont.railHeading)
                    .foregroundStyle(JLColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                ProgressArcControl(value: screen.progress, isEnabled: !viewModel.isSaving) { value in
                    Task { await viewModel.commit(value) }
                }
                .frame(maxWidth: 340)
                stepper(screen)
                    .frame(maxWidth: 340)
                // In the content rather than the sheet's toolbar: glass toolbar text buttons
                // fail the contrast and Dynamic Type audits.
                Button {
                    dismiss()
                } label: {
                    Text("Done").frame(maxWidth: .infinity)
                }
                .buttonStyle(.jlPrimary)
                .frame(maxWidth: 340)
                .accessibilityIdentifier(A11yID.Progress.done)
            }
            .padding(JLSpacing.large)
            .frame(maxWidth: .infinity)
        }
    }
}

#Preview("51 %") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ProgressSheet(viewModel: ProgressViewModelPreview.playing(51), onRate: {})
    }
}

#Preview("Completed, light") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ProgressSheet(viewModel: ProgressViewModelPreview.playing(100), onRate: {})
    }
    .preferredColorScheme(.light)
}

#Preview("Empty (removed)") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ProgressSheet(viewModel: ProgressViewModelPreview(state: .empty), onRate: {})
    }
}

#Preview("Error") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ProgressSheet(viewModel: ProgressViewModelPreview(state: .failed(.server)), onRate: {})
    }
}

#Preview("AX5") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ProgressSheet(viewModel: ProgressViewModelPreview.playing(51), onRate: {})
    }
    .dynamicTypeSize(.accessibility5)
}
