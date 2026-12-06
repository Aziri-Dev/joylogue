import SwiftUI

/// A badge medallion, ported from Expo's Skia drawing (`components/badge-medallion.tsx`): a
/// rounded hexagon in layers (drop shadow, dark keyline, metal rim with a sweep highlight, inner
/// bevel, radial face, edge strokes) and the badge's symbol embossed on the face. The metal follows
/// the highest earned tier (standard, bronze, silver, gold); locked badges are dark with a faded
/// symbol. Decorative: the title and state next to it carry the meaning (never color alone).
struct BadgeMedallion: View {
    let systemImage: String
    /// The highest earned tier; `nil` while the badge is locked.
    let tier: BadgeTier?
    var size: CGFloat = 96

    /// The medallion's mid-tone, for a glow behind it that reads as the same material.
    static func glowColor(for tier: BadgeTier?) -> Color {
        MedallionMaterial(tier: tier).face[1]
    }

    var body: some View {
        let material = MedallionMaterial(tier: tier)
        let isLocked = tier == nil
        ZStack {
            MedallionShape(inset: 0.088, cornerRadius: 0.08, offsetY: 0.025)
                .fill(MedallionMaterial.shadow)
                .blur(radius: size * 0.035)

            MedallionShape(inset: 0.052, cornerRadius: 0.082)
                .fill(MedallionMaterial.keyline)

            MedallionShape(inset: 0.07, cornerRadius: 0.076)
                .fill(LinearGradient(stops: Self.stops(material.rim, [0, 0.24, 0.52, 0.78, 1]), startPoint: UnitPoint(x: 0.16, y: 0.08), endPoint: UnitPoint(x: 0.82, y: 0.9)))
            MedallionShape(inset: 0.07, cornerRadius: 0.076)
                .fill(AngularGradient(
                    stops: Self.stops([.white.opacity(0.22), .white.opacity(0), .black.opacity(0.22), .white.opacity(0.08), .white.opacity(0.22)], [0, 0.2, 0.5, 0.78, 1]),
                    center: UnitPoint(x: 0.5, y: 0.48),
                    startAngle: .degrees(-115),
                    endAngle: .degrees(245)
                ))

            MedallionShape(inset: 0.118, cornerRadius: 0.07)
                .fill(LinearGradient(stops: Self.stops([MedallionMaterial.bevelDark.opacity(0.82), MedallionMaterial.bevelDark.opacity(0.58), .white.opacity(0.16)], [0, 0.56, 1]), startPoint: UnitPoint(x: 0.24, y: 0.1), endPoint: UnitPoint(x: 0.78, y: 0.9)))

            MedallionShape(inset: 0.16, cornerRadius: 0.062)
                .fill(RadialGradient(stops: Self.stops(material.face, [0, 0.34, 0.7, 1]), center: UnitPoint(x: 0.38, y: 0.29), startRadius: 0, endRadius: size * 0.58))
            MedallionShape(inset: 0.16, cornerRadius: 0.062)
                .fill(LinearGradient(stops: Self.stops([.white.opacity(0.11), .white.opacity(0), .black.opacity(0.24)], [0, 0.44, 1]), startPoint: UnitPoint(x: 0.3, y: 0.12), endPoint: UnitPoint(x: 0.7, y: 0.92)))

            MedallionShape(inset: 0.07, cornerRadius: 0.076)
                .stroke(LinearGradient(stops: Self.stops([.white.opacity(0.74), .white.opacity(0.18), .white.opacity(0), .black.opacity(0.54)], [0, 0.34, 0.62, 1]), startPoint: UnitPoint(x: 0.12, y: 0.08), endPoint: UnitPoint(x: 0.88, y: 0.9)), lineWidth: max(1, size * 0.014))
            MedallionShape(inset: 0.16, cornerRadius: 0.062)
                .stroke(LinearGradient(stops: Self.stops([.white.opacity(0.18), .white.opacity(0.04), .black.opacity(0.38)], [0, 0.48, 1]), startPoint: UnitPoint(x: 0.24, y: 0.12), endPoint: UnitPoint(x: 0.76, y: 0.88)), lineWidth: max(1, size * 0.012))

            symbol
                .foregroundStyle(.black.opacity(isLocked ? 0.5 : 0.46))
                .offset(y: size * 0.018)
            symbol
                .foregroundStyle(isLocked ? MedallionMaterial.symbol.opacity(0.2) : MedallionMaterial.symbol)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var symbol: some View {
        Image(systemName: systemImage)
            .resizable()
            .scaledToFit()
            .frame(width: size * 0.32, height: size * 0.32)
    }

    private static func stops(_ colors: [Color], _ locations: [CGFloat]) -> [Gradient.Stop] {
        zip(colors, locations).map { Gradient.Stop(color: $0, location: $1) }
    }
}

/// The medallion outline: a hexagon with a pointed top and bottom, slightly narrower at the top,
/// with quadratic rounded corners (`createMedallionPath`). Insets and radius are fractions of the
/// side length.
private nonisolated struct MedallionShape: Shape {
    let inset: CGFloat
    let cornerRadius: CGFloat
    var offsetY: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let size = min(rect.width, rect.height)
        let left = rect.minX + size * inset
        let right = rect.minX + size - size * inset
        let top = rect.minY + size * (inset + offsetY)
        let bottom = rect.minY + size - size * inset + size * offsetY
        let center = rect.minX + size / 2
        let width = right - left
        let height = bottom - top
        let points = [
            CGPoint(x: center, y: top),
            CGPoint(x: right - width * 0.055, y: top + height * 0.19),
            CGPoint(x: right, y: top + height * 0.7),
            CGPoint(x: center, y: bottom),
            CGPoint(x: left, y: top + height * 0.7),
            CGPoint(x: left + width * 0.055, y: top + height * 0.19),
        ]
        let radius = size * cornerRadius
        var path = Path()
        for (index, point) in points.enumerated() {
            let previous = points[(index + points.count - 1) % points.count]
            let next = points[(index + 1) % points.count]
            let start = Self.point(from: point, toward: previous, distance: radius)
            let end = Self.point(from: point, toward: next, distance: radius)
            if index == 0 {
                path.move(to: start)
            } else {
                path.addLine(to: start)
            }
            path.addQuadCurve(to: end, control: point)
        }
        path.closeSubpath()
        return path
    }

    private static func point(from: CGPoint, toward: CGPoint, distance: CGFloat) -> CGPoint {
        let dx = toward.x - from.x
        let dy = toward.y - from.y
        let length = hypot(dx, dy)
        guard length > 0 else { return from }
        let scale = min(distance / length, 0.45)
        return CGPoint(x: from.x + dx * scale, y: from.y + dy * scale)
    }
}

/// Expo's metal palettes. Fixed in both appearances: they paint an object, not UI chrome, and the
/// only thing on them is the light symbol on the dark face.
private struct MedallionMaterial {
    let face: [Color]
    let rim: [Color]

    init(tier: BadgeTier?) {
        switch tier {
        case .standard:
            face = [Self.rgb(0x44484F), Self.rgb(0x303339), Self.rgb(0x212328), Self.rgb(0x121315)]
            rim = [Self.rgb(0xAEB3BC), Self.rgb(0x747982), Self.rgb(0x3E4249), Self.rgb(0x5D626B), Self.rgb(0x969BA4)]
        case .bronze:
            face = [Self.rgb(0x8A5739), Self.rgb(0x6B402B), Self.rgb(0x4B2B20), Self.rgb(0x271713)]
            rim = [Self.rgb(0xF0B17C), Self.rgb(0xC47A47), Self.rgb(0x784126), Self.rgb(0x9B5934), Self.rgb(0xE5A06B)]
        case .silver:
            face = [Self.rgb(0x7B8592), Self.rgb(0x59616C), Self.rgb(0x394049), Self.rgb(0x1F2329)]
            rim = [Self.rgb(0xFFFFFF), Self.rgb(0xD7DDE5), Self.rgb(0x87919D), Self.rgb(0xB5BDC7), Self.rgb(0xEEF1F5)]
        case .gold:
            face = [Self.rgb(0x9A742E), Self.rgb(0x78571E), Self.rgb(0x533A12), Self.rgb(0x2E200B)]
            rim = [Self.rgb(0xFFEAA5), Self.rgb(0xE3B84F), Self.rgb(0x936A1D), Self.rgb(0xC58C27), Self.rgb(0xF3D078)]
        case nil:
            face = [Self.rgb(0x292B2F), Self.rgb(0x1D1F22), Self.rgb(0x151618), Self.rgb(0x0D0E10)]
            rim = [Self.rgb(0x565960), Self.rgb(0x3A3D42), Self.rgb(0x202226), Self.rgb(0x2D3034), Self.rgb(0x474A50)]
        }
    }

    static let shadow = Color.black.opacity(0.72)
    static let keyline = rgb(0x07080A)
    static let bevelDark = rgb(0x050608)
    static let symbol = rgb(0xF5F5F5)

    private static func rgb(_ hex: UInt32) -> Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

#Preview("Medallions") {
    VStack(spacing: JLSpacing.large) {
        HStack(spacing: JLSpacing.medium) {
            BadgeMedallion(systemImage: "bookmark.fill", tier: .standard, size: 88)
            BadgeMedallion(systemImage: "checkmark", tier: .bronze, size: 88)
            BadgeMedallion(systemImage: "star.fill", tier: .silver, size: 88)
        }
        HStack(spacing: JLSpacing.medium) {
            BadgeMedallion(systemImage: "gamecontroller.fill", tier: .gold, size: 88)
            BadgeMedallion(systemImage: "link", tier: nil, size: 88)
            BadgeMedallion(systemImage: "die.face.5.fill", tier: nil, size: 88)
        }
        BadgeMedallion(systemImage: "diamond.fill", tier: .gold, size: 180)
    }
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(JLColor.background)
}
