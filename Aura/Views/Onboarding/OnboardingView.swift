import SwiftUI

/// Bienvenida en pocos pasos. `onFinish(true)` abre el registro de una migraña de inmediato.
struct OnboardingView: View {
    var onFinish: (Bool) -> Void

    private enum Step: Int, CaseIterable { case welcome, scale, sex, health, location, done }

    @State private var step: Step = .welcome
    @AppStorage("painScale") private var painScale = 10
    @AppStorage("sex") private var sex = ""
    @AppStorage("healthEnabled") private var healthEnabled = false
    @AppStorage("hasPressureLocation") private var hasLocation = false
    @AppStorage("pressureCity") private var city = ""
    @State private var busy = false

    var body: some View {
        VStack(spacing: 0) {
            if step != .welcome {
                HStack {
                    Button {
                        withAnimation { step = Step(rawValue: step.rawValue - 1) ?? .welcome }
                    } label: {
                        Image(systemName: "chevron.left").font(.headline)
                            .frame(width: 40, height: 40)
                            .background(Theme.fill, in: Circle())
                    }
                    .foregroundStyle(.primary)
                    ProgressView(value: Double(step.rawValue), total: Double(Step.allCases.count - 1))
                        .tint(Theme.rose)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }

            ScrollView {
                VStack(spacing: 22) {
                    content
                }
                .padding(.horizontal, 24)
                .padding(.top, 30)
                .frame(maxWidth: .infinity)
            }

            footer
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
        }
        .background(Theme.background)
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .welcome:
            AuraMark(size: 170).padding(.top, 40)
            Text("Aura").font(.system(size: 44, weight: .bold, design: .rounded))
            Text("Tu diario de migraña. Registra cada crisis en segundos, descubre tus patrones y llévale un informe claro a tu médico.")
                .font(.title3)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

        case .scale:
            title("¿Cómo prefieres medir el dolor?", "Puedes cambiarlo después en Perfil.")
            choice("Escala de 10 puntos", detail: "Más precisión: del 1 al 10", selected: painScale == 10) { painScale = 10 }
            choice("3 niveles", detail: "Más simple: leve, moderada o severa", selected: painScale == 3) { painScale = 3 }

        case .sex:
            title("¿Cuál es tu sexo?", "Solo se usa en tus informes. Es opcional.")
            ForEach(Catalog.sexes, id: \.self) { s in
                choice(s, selected: sex == s) { sex = s }
            }

        case .health:
            Image(systemName: "heart.fill")
                .font(.system(size: 60))
                .foregroundStyle(.red)
                .padding(.top, 20)
            title("Conectar con Apple Salud", "Aura guardará cada migraña como «Dolor de cabeza» con su gravedad, para que la veas junto a tu sueño, ciclo y actividad.")
            if healthEnabled {
                Label("Conectado", systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.headline)
            }

        case .location:
            CloudBadge().scaleEffect(1.4).padding(.top, 20)
            title("Presión atmosférica", "Muchas personas notan migrañas con los cambios de clima. Elige tu ciudad para comparar tus crisis con la presión.")
            if hasLocation {
                Label(city, systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.headline)
            }
            LocationPicker()
                .padding(16)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

        case .done:
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 70))
                .foregroundStyle(Theme.auraGradient)
                .padding(.top, 40)
            title("¡Todo listo!", "Cuando empiece una migraña, toca el botón ⚡. Puedes registrar también las pasadas desde el calendario.")
            Text("Aura no reemplaza la opinión médica. Ante un dolor repentino e intenso o distinto a lo habitual, busca atención urgente.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    @ViewBuilder
    private var footer: some View {
        VStack(spacing: 10) {
            switch step {
            case .health where !healthEnabled:
                Button {
                    busy = true
                    Task { @MainActor in
                        healthEnabled = await HealthKitManager.shared.requestAccess()
                        busy = false
                        next()
                    }
                } label: { Text(busy ? "Conectando…" : "Conectar") }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(busy)
                Button("Ahora no") { next() }.foregroundStyle(.secondary)

            case .location where !hasLocation:
                Button("Ahora no") { next() }
                    .buttonStyle(PrimaryButtonStyle(gradient: Theme.violetGradient))

            case .done:
                Button("Registrar una migraña ahora") { onFinish(true) }
                    .buttonStyle(PrimaryButtonStyle())
                Button("Ir al resumen") { onFinish(false) }.foregroundStyle(.secondary)

            default:
                Button(step == .welcome ? "Comenzar" : "Continuar") { next() }
                    .buttonStyle(PrimaryButtonStyle())
                if step == .sex {
                    Button("Prefiero no decir") { sex = ""; next() }.foregroundStyle(.secondary)
                }
            }
        }
    }

    private func next() {
        withAnimation { step = Step(rawValue: step.rawValue + 1) ?? .done }
    }

    private func title(_ t: String, _ subtitle: String) -> some View {
        VStack(spacing: 10) {
            Text(t).font(.title.bold()).multilineTextAlignment(.center)
            Text(subtitle).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
    }

    private func choice(_ text: String, detail: String? = nil, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(text).font(.headline)
                    if let detail { Text(detail).font(.subheadline).foregroundStyle(.secondary) }
                }
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(selected ? Theme.rose : Color.secondary)
            }
            .padding(18)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(selected ? Theme.rose : Color.clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }
}
