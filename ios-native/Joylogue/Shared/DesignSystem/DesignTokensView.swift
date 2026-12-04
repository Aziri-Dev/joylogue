import SwiftUI

/// Catalog of every design token, each color shown in both appearances side by side.
/// Developer screen: reachable through previews and, in debug builds, `-designTokens`.
struct DesignTokensView: View {
    var body: some View {
        List {
            Section {
                ForEach(JLColor.assetNames, id: \.self) { name in
                    ColorTokenRow(assetName: name)
                }
            } header: {
                Text("Colors")
            }

            Section {
                ForEach(FontToken.all) { token in
                    VStack(alignment: .leading, spacing: JLSpacing.xxSmall) {
                        Text(verbatim: "Joylogue")
                            .font(token.font)
                            .foregroundStyle(JLColor.textPrimary)
                        Text(verbatim: token.name)
                            .font(JLFont.caption)
                            .jlSecondaryText()
                    }
                    .accessibilityElement(children: .combine)
                }
                VStack(alignment: .leading, spacing: JLSpacing.xxSmall) {
                    Text(verbatim: "51%")
                        .jlMetricFont()
                        .foregroundStyle(JLColor.textPrimary)
                    Text(verbatim: "metric")
                        .font(JLFont.caption)
                        .jlSecondaryText()
                }
                .accessibilityElement(children: .combine)
            } header: {
                Text("Typography")
            }

            Section {
                ForEach(LengthToken.spacing) { token in
                    LengthTokenRow(token: token) {
                        Capsule()
                            .fill(JLColor.accent)
                            .frame(width: token.value, height: JLSpacing.xSmall)
                    }
                }
            } header: {
                Text("Spacing")
            }

            Section {
                ForEach(LengthToken.radius) { token in
                    LengthTokenRow(token: token) {
                        RoundedRectangle(cornerRadius: token.value, style: .continuous)
                            .fill(JLColor.surfaceElevated)
                            .strokeBorder(JLColor.controlBorder, lineWidth: 1)
                            .frame(width: 64, height: 44)
                    }
                }
            } header: {
                Text("Radius")
            }
        }
        .scrollContentBackground(.hidden)
        .background(JLColor.background)
        .navigationTitle("Design tokens")
    }
}

private struct ColorTokenRow: View {
    let assetName: String

    var body: some View {
        HStack(spacing: JLSpacing.medium) {
            Text(verbatim: assetName)
                .font(JLFont.callout)
                .foregroundStyle(JLColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            swatch(.light)
            swatch(.dark)
        }
        .accessibilityElement(children: .combine)
    }

    private func swatch(_ scheme: ColorScheme) -> some View {
        VStack(spacing: JLSpacing.xxSmall) {
            RoundedRectangle(cornerRadius: JLRadius.small, style: .continuous)
                .fill(Color(assetName))
                .strokeBorder(Color("JLControlBorder"), lineWidth: 1)
                .frame(width: 52, height: 32)
                .environment(\.colorScheme, scheme)
                .accessibilityHidden(true)
            Text(scheme == .light ? "Light" : "Dark")
                .font(JLFont.captionSmall)
                .jlSecondaryText()
        }
    }
}

private struct LengthTokenRow<Sample: View>: View {
    let token: LengthToken
    @ViewBuilder let sample: Sample

    var body: some View {
        HStack(spacing: JLSpacing.medium) {
            Text(verbatim: "\(token.name) · \(Int(token.value)) pt")
                .font(JLFont.callout)
                .foregroundStyle(JLColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            sample.accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct FontToken: Identifiable {
    let name: String
    let font: Font
    var id: String { name }

    static let all: [FontToken] = [
        FontToken(name: "hero", font: JLFont.hero),
        FontToken(name: "title", font: JLFont.title),
        FontToken(name: "railHeading", font: JLFont.railHeading),
        FontToken(name: "body", font: JLFont.body),
        FontToken(name: "callout", font: JLFont.callout),
        FontToken(name: "caption", font: JLFont.caption),
        FontToken(name: "captionSmall", font: JLFont.captionSmall),
    ]
}

private struct LengthToken: Identifiable {
    let name: String
    let value: CGFloat
    var id: String { name }

    static let spacing: [LengthToken] = [
        LengthToken(name: "xxSmall", value: JLSpacing.xxSmall),
        LengthToken(name: "xSmall", value: JLSpacing.xSmall),
        LengthToken(name: "medium", value: JLSpacing.medium),
        LengthToken(name: "large", value: JLSpacing.large),
        LengthToken(name: "xLarge", value: JLSpacing.xLarge),
    ]

    static let radius: [LengthToken] = [
        LengthToken(name: "small", value: JLRadius.small),
        LengthToken(name: "medium", value: JLRadius.medium),
        LengthToken(name: "large", value: JLRadius.large),
        LengthToken(name: "coverMax", value: JLRadius.coverMax),
    ]
}

#Preview("Dark") {
    NavigationStack { DesignTokensView() }
        .preferredColorScheme(.dark)
}

#Preview("Light") {
    NavigationStack { DesignTokensView() }
        .preferredColorScheme(.light)
}

#Preview("AX5") {
    NavigationStack { DesignTokensView() }
        .dynamicTypeSize(.accessibility5)
}
