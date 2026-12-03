import SwiftUI
import SwiftData
import Charts

struct SummaryView: View {
    @Binding var tab: AppTab
    @Environment(\.modelContext) private var context
    @Query(sort: \Episode.start, order: .reverse) private var episodes: [Episode]
    @Query(sort: \DayLog.date, order: .reverse) private var dayLogs: [DayLog]
    @State private var editing: EditorRequest?
    @State private var showDayLog = false

    var body: some View {
        let index = DayIndex(episodes: episodes, logs: dayLogs)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Group {
                        SectionHeader(title: "Hoy")
                        todayCard
                        dayLogCard

                        SectionHeader(title: "Semana")
                        weekCard(index)
                    }

                    SectionHeader(title: "Presión atmosférica")
                    NavigationLink { PressureView() } label: { PressureSummaryCard() }
                        .buttonStyle(.plain)

                    SectionHeader(title: Fmt.monthYear(Date()))
                    monthCard

                    SectionHeader(title: "Herramientas")
                    Button { tab = .reports } label: {
                        ToolRow(icon: "chart.xyaxis.line", tint: Theme.rose,
                                title: "Informe de migraña", subtitle: "Descubre tus patrones")
                    }
                    .buttonStyle(.plain)
                    NavigationLink { MidasView() } label: {
                        ToolRow(icon: "list.clipboard", tint: Theme.violet,
                                title: "Cuestionario MIDAS", subtitle: "Cuánto afecta la migraña a tu vida")
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Theme.background)
            .navigationTitle("Resumen")
            .fullScreenCover(item: $editing) { req in
                LogEpisodeView(episode: req.episode, defaultStart: req.date)
            }
            .sheet(isPresented: $showDayLog) { DayLogSheet(date: Date()) }
        }
    }

    // MARK: Hoy

    @ViewBuilder
    private var todayCard: some View {
        if let ongoing = episodes.first(where: { $0.isOngoing }) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Pill(text: "Migraña en curso", color: ongoing.severity.color, textColor: ongoing.severity.textColor)
                    Spacer()
                    Text("Intensidad \(ongoing.intensity)").font(.subheadline).foregroundStyle(.secondary)
                }
                TimelineView(.periodic(from: .now, by: 60)) { _ in
                    Text("Desde las \(Fmt.time(ongoing.start)) · \(Fmt.duration(ongoing.duration))")
                        .font(.title3.weight(.semibold))
                }
                HStack(spacing: 10) {
                    Button("Editar") { editing = EditorRequest(episode: ongoing) }
                        .buttonStyle(.bordered)
                    Button("Terminó ahora") { EpisodeActions.finish(ongoing, context: context) }
                        .buttonStyle(.borderedProminent)
                }
            }
            .card()
        } else if let last = episodes.first {
            let days = last.effectiveEnd.days(to: Date())
            Button {
                editing = EditorRequest(episode: last)
            } label: {
                HStack(spacing: 16) {
                    if days == 0 {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(Theme.rose)
                            .frame(width: 56)
                    } else {
                        Text("\(days)")
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .frame(minWidth: 56)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(days == 0 ? "Migraña hoy" : (days == 1 ? "Día sin dolor" : "Días sin dolor"))
                            .font(.headline)
                        Text("La última migraña fue el \(Fmt.day(last.start))")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                }
                .card()
            }
            .buttonStyle(.plain)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Pill(text: "Sin dolor")
                Text("Aún no hay migrañas registradas. Toca ⚡ cuando empiece una.")
                    .foregroundStyle(.secondary)
            }
            .card()
        }
    }

    private var dayLogCard: some View {
        let todayLog = dayLogs.first { $0.date.isToday }
        let detail: String = {
            guard let log = todayLog else { return "Medicamentos o notas de un día sin migraña" }
            let meds = log.meds.map(\.displayName).joined(separator: ", ")
            return meds.isEmpty ? log.note : meds
        }()
        return Button {
            showDayLog = true
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(Theme.auraGradient, lineWidth: 3).frame(width: 44, height: 44)
                    if todayLog != nil {
                        Image(systemName: "checkmark").font(.headline).foregroundStyle(Theme.rose)
                    }
                }
                .frame(width: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Registro del día").font(.headline)
                    Text(detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: todayLog == nil ? "plus" : "pencil")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .frame(width: 36, height: 36)
                    .background(Theme.fill, in: Circle())
            }
            .card()
        }
        .buttonStyle(.plain)
    }

    // MARK: Semana

    private func weekCard(_ index: DayIndex) -> some View {
        let days = (0..<7).map { Date().startOfDay.adding(days: $0 - 6) }
        let medCount = days.reduce(0) { $0 + (index.medCount[$1] ?? 0) }
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 0) {
                ForEach(days, id: \.self) { d in
                    let severity = index.severity[d]
                    VStack(spacing: 5) {
                        Text(Fmt.weekdayLetter(d))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(severity?.textColor ?? Color.primary)
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(severity?.color ?? Theme.fill))
                            .overlay {
                                if d.isToday { Circle().stroke(Color.primary, lineWidth: 1.5).padding(-3) }
                            }
                        Circle()
                            .fill(index.medDays.contains(d) ? Theme.violet : Color.clear)
                            .frame(width: 5, height: 5)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            HStack(spacing: 8) {
                Image(systemName: "pills.fill").foregroundStyle(Theme.violet)
                Text(medCount == 0 ? "Sin medicación esta semana"
                     : "Medicación: \(medCount) \(medCount == 1 ? "vez" : "veces")")
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline)
        }
        .card()
    }

    // MARK: Mes

    private var monthCard: some View {
        let stats = ReportStats(episodes: Array(episodes), dayLogs: Array(dayLogs),
                                start: Date().startOfMonth, end: Date())
        return HStack(spacing: 20) {
            ZStack {
                if stats.attackCount == 0 {
                    Circle().stroke(Theme.fill, lineWidth: 16)
                } else {
                    Chart(Array(Severity.allCases.reversed())) { s in
                        SectorMark(angle: .value("Migrañas", stats.count(s)),
                                   innerRadius: .ratio(0.74), angularInset: 2)
                            .foregroundStyle(s.color)
                            .cornerRadius(4)
                    }
                    .chartLegend(.hidden)
                }
                VStack(spacing: 0) {
                    Text("\(stats.attackCount)")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                    Text(stats.attackCount == 1 ? "migraña" : "migrañas")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 130, height: 130)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(Severity.allCases.reversed())) { s in
                    legendRow(count: stats.count(s), label: s.label, color: s.color, textColor: s.textColor)
                }
                legendRow(count: stats.freeDays, label: "Días sin dolor", color: Theme.fill, textColor: .primary)
            }
        }
        .card()
    }

    private func legendRow(count: Int, label: String, color: Color, textColor: Color) -> some View {
        HStack(spacing: 10) {
            Text("\(count)")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(textColor)
                .frame(minWidth: 30, minHeight: 30)
                .background(color, in: Circle())
            Text(label).font(.subheadline)
        }
    }
}

/// Tarjeta pequeña de presión para el Resumen.
struct PressureSummaryCard: View {
    @AppStorage("hasPressureLocation") private var hasLocation = false
    @AppStorage("pressureLat") private var lat = 0.0
    @AppStorage("pressureLon") private var lon = 0.0
    @AppStorage("pressureCity") private var city = ""
    @StateObject private var model = PressureModel()

    var body: some View {
        HStack(spacing: 14) {
            CloudBadge()
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }
        .card()
        .contentShape(Rectangle())
        .task(id: "\(lat),\(lon),\(hasLocation)") {
            guard hasLocation else { return }
            await model.load(lat: lat, lon: lon, from: Date().adding(days: -1), to: Date().adding(days: 1))
        }
    }

    private var title: String {
        guard hasLocation else { return "Mi sensibilidad a la presión" }
        guard let t = model.trend3h() else { return "Presión en \(city)" }
        if t >= 1 { return "La presión está subiendo" }
        if t <= -1 { return "La presión está bajando" }
        return "La presión está estable"
    }

    private var subtitle: String {
        guard hasLocation else { return "Configura tu ubicación para empezar" }
        if let p = model.current() { return "\(city) · \(Int(p.hPa.rounded())) hPa · ver pronóstico" }
        return "\(city) · ver pronóstico y relación con tus migrañas"
    }
}
