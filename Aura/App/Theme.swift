import SwiftUI

// MARK: - Colores y estilos de Aura

enum Theme {
    static let rose = Color(red: 0.925, green: 0.329, blue: 0.494)
    static let roseLight = Color(red: 0.965, green: 0.620, blue: 0.720)
    static let violet = Color(red: 0.420, green: 0.360, blue: 0.910)
    static let violetLight = Color(red: 0.700, green: 0.660, blue: 0.970)

    static let mild = Color(red: 0.980, green: 0.800, blue: 0.860)
    static let moderate = Color(red: 0.950, green: 0.580, blue: 0.700)
    static let severe = Color(red: 0.900, green: 0.270, blue: 0.450)

    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let background = Color(uiColor: .systemGroupedBackground)
    static let fill = Color(uiColor: .tertiarySystemFill)

    static let skin = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(white: 0.30, alpha: 1)
            : UIColor(red: 0.97, green: 0.92, blue: 0.89, alpha: 1)
    })

    static let roseGradient = LinearGradient(
        colors: [Color(red: 0.97, green: 0.45, blue: 0.58), Color(red: 0.88, green: 0.27, blue: 0.47)],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    static let auraGradient = LinearGradient(
        colors: [Color(red: 0.97, green: 0.47, blue: 0.60), Color(red: 0.55, green: 0.42, blue: 0.95)],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    static let violetGradient = LinearGradient(
        colors: [Color(red: 0.55, green: 0.47, blue: 0.97), Color(red: 0.36, green: 0.29, blue: 0.85)],
        startPoint: .top, endPoint: .bottom)
}

// MARK: - Tarjeta

struct CardStyle: ViewModifier {
    var padding: CGFloat = 18
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

extension View {
    func card(padding: CGFloat = 18) -> some View { modifier(CardStyle(padding: padding)) }
}

struct PrimaryButtonStyle: ButtonStyle {
    var gradient: LinearGradient = Theme.roseGradient
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(gradient, in: Capsule())
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Piezas comunes

struct SectionHeader: View {
    let title: String
    var trailing: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.title2.bold())
            Spacer()
            if let trailing { Text(trailing).foregroundStyle(.secondary) }
        }
        .padding(.top, 10)
    }
}

struct CardHeader: View {
    let icon: String
    let title: String
    var tint: Color = Theme.rose
    var detail: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: icon).foregroundStyle(tint)
            Text(title).font(.headline)
            Spacer(minLength: 8)
            if let detail {
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
            }
        }
    }
}

struct Pill: View {
    let text: String
    var color: Color = Theme.fill
    var textColor: Color = .primary
    var body: some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .foregroundStyle(textColor)
            .background(color, in: Capsule())
    }
}

struct ToolRow: View {
    let icon: String
    let tint: Color
    let title: String
    let subtitle: String
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(tint)
                .frame(width: 52, height: 52)
                .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }
        .card()
        .contentShape(Rectangle())
    }
}

/// Logotipo propio de Aura: un halo de círculos desplazados.
struct AuraMark: View {
    var size: CGFloat = 120
    var body: some View {
        ZStack {
            Circle().fill(Theme.auraGradient.opacity(0.18))
                .frame(width: size, height: size)
            Circle().fill(Theme.auraGradient.opacity(0.35))
                .frame(width: size * 0.72, height: size * 0.72)
                .offset(x: size * 0.05, y: -size * 0.04)
            Circle().fill(Theme.auraGradient)
                .frame(width: size * 0.44, height: size * 0.44)
                .offset(x: size * 0.09, y: -size * 0.07)
            Circle().fill(.white)
                .frame(width: size * 0.12, height: size * 0.12)
                .offset(x: size * 0.15, y: -size * 0.13)
        }
        .frame(width: size, height: size)
    }
}

struct CloudBadge: View {
    var body: some View {
        ZStack {
            Image(systemName: "cloud.fill")
                .font(.system(size: 30))
                .foregroundStyle(Theme.violet)
            Image(systemName: "sparkle")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.rose)
                .offset(x: 18, y: -16)
        }
        .frame(width: 52, height: 52)
        .background(Theme.violet.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
