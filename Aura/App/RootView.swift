import SwiftUI
import SwiftData

enum AppTab: String, CaseIterable, Identifiable {
    case summary, calendar, reports, profile
    var id: String { rawValue }
    var title: String {
        switch self {
        case .summary: return "Resumen"
        case .calendar: return "Calendario"
        case .reports: return "Informes"
        case .profile: return "Perfil"
        }
    }
    var icon: String {
        switch self {
        case .summary: return "square.grid.2x2.fill"
        case .calendar: return "calendar"
        case .reports: return "chart.bar.fill"
        case .profile: return "person.fill"
        }
    }
}

struct EditorRequest: Identifiable {
    let id = UUID()
    var episode: Episode? = nil
    var date: Date = Date()
}

struct RootView: View {
    @AppStorage("onboarded") private var onboarded = false
    @State private var tab: AppTab = .summary
    @State private var editor: EditorRequest?

    var body: some View {
        Group {
            if onboarded {
                mainView
            } else {
                OnboardingView { logNow in
                    withAnimation { onboarded = true }
                    if logNow { editor = EditorRequest() }
                }
            }
        }
        .fullScreenCover(item: $editor) { req in
            LogEpisodeView(episode: req.episode, defaultStart: req.date)
        }
    }

    private var mainView: some View {
        ZStack {
            switch tab {
            case .summary: SummaryView(tab: $tab)
            case .calendar: CalendarView()
            case .reports: ReportsView()
            case .profile: ProfileView()
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            TabBar(tab: $tab) { editor = EditorRequest() }
        }
    }
}

/// Barra flotante con las 4 secciones y el botón ⚡ para registrar.
struct TabBar: View {
    @Binding var tab: AppTab
    var onAdd: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 0) {
                ForEach(AppTab.allCases) { t in
                    Button {
                        tab = t
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: t.icon).font(.system(size: 19, weight: .semibold))
                            Text(t.title).font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .foregroundStyle(tab == t ? Theme.rose : Color.primary)
                        .background {
                            if tab == t { Capsule().fill(Color.primary.opacity(0.07)) }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(tab == t ? .isSelected : [])
                }
            }
            .padding(5)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().stroke(Color.primary.opacity(0.06)))
            .shadow(color: .black.opacity(0.08), radius: 12, y: 4)

            Button(action: onAdd) {
                Image(systemName: "bolt.fill")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 62, height: 62)
                    .background(Circle().fill(Theme.roseGradient))
                    .shadow(color: Theme.rose.opacity(0.45), radius: 10, y: 4)
            }
            .accessibilityLabel("Registrar migraña")
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
    }
}
