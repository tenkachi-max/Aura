import SwiftUI
import SwiftData
import Charts

enum ReportRange: String, CaseIterable, Identifiable {
    case d30 = "30 días"
    case d90 = "90 días"
    case all = "Todo"
    case custom = "Personal."
    var id: String { rawValue }
}

struct ReportsView: View {
    @Query(sort: \Episode.start) private var episodes: [Episode]
    @Query private var dayLogs: [DayLog]
    @State private var range: ReportRange = .d30
    @State private var customStart = Date().adding(days: -29)
    @State private var customEnd = Date()
    @State private var share: ShareItem?

    private var period: (start: Date, end: Date) {
        let today = Date()
        switch range {
        case .d30: return (today.adding(days: -29), today)
        case .d90: return (today.adding(days: -89), today)
        case .all: return (episodes.first?.start ?? today.adding(days: -29), today)
        case .custom: return (min(customStart, customEnd), max(customStart, customEnd))
        }
    }

    var body: some View {
        let p = period
        let stats = ReportStats(episodes: episodes, dayLogs: dayLogs, start: p.start, end: p.end)
        let monthly = MonthCount.recent(episodes)
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Picker("Período", selection: $range) {
                        ForEach(ReportRange.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if range == .custom {
                        VStack(spacing: 10) {
                            DatePicker("Desde", selection: $customStart, in: ...Date(), displayedComponents: .date)
                            DatePicker("Hasta", selection: $customEnd, in: ...Date(), displayedComponents: .date)
                        }
                        .card(padding: 14)
                    }

                    ReportContent(stats: stats, monthly: monthly)

                    if stats.attackCount > 0 {
                        Button {
                            exportPDF(stats: stats, monthly: monthly)
                        } label: {
                            Label("Exportar informe PDF", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.top, 6)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Theme.background)
            .navigationTitle("Informes")
            .sheet(item: $share) { item in ShareSheet(items: [item.url]) }
        }
    }

    @MainActor
    private func exportPDF(stats: ReportStats, monthly: [MonthCount]) {
        let page = ReportPDFPage(stats: stats, monthly: monthly)
        if let url = PDFExporter.render(page, fileName: "Informe de migraña \(Fmt.dayYear(stats.end))") {
            share = ShareItem(url: url)
        }
    }
}

/// Página para el PDF (siempre en modo claro).
struct ReportPDFPage: View {
    let stats: ReportStats
    let monthly: [MonthCount]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                AuraMark(size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Informe de migraña").font(.title2.bold())
                    Text("\(Fmt.dayYear(stats.start)) – \(Fmt.dayYear(stats.end))")
                        .foregroundStyle(.secondary)
                }
            }
            ReportContent(stats: stats, monthly: monthly)
            Text("Generado con Aura el \(Fmt.dayYear(Date())). Este informe no reemplaza una evaluación médica.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(width: 595)
        .background(Color(uiColor: .systemGroupedBackground))
        .environment(\.colorScheme, .light)
    }
}

// MARK: - Contenido del informe

struct ReportContent: View {
    let stats: ReportStats
    let monthly: [MonthCount]

    var body: some View {
        VStack(spacing: 14) {
            totalsCard
            if stats.attackCount == 0 {
                VStack(spacing: 10) {
                    Image(systemName: "bolt.heart").font(.largeTitle).foregroundStyle(Theme.rose)
                    Text("No hay migrañas en este período").font(.headline)
                    Text("Registra tus migrañas con el botón ⚡ para ver informes detallados.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .card(padding: 28)
            } else {
                Group {
                    frequencyCard
                    severityCard
                    onsetCard
                    durationCard
                    weekdayCard
                    locationCard
                    medsCard
                }
                tallyCard(icon: "waveform.path.ecg", title: "Síntomas", items: stats.tally(\.symptoms))
                tallyCard(icon: "scope", title: "Desencadenantes", items: stats.tally(\.triggers))
                tallyCard(icon: "leaf.fill", title: "Métodos de alivio", items: stats.tally(\.relief))
                notesCard
            }
        }
    }

    private var totalsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            CardHeader(icon: "calendar", title: "Resumen",
                       detail: "\(Fmt.day(stats.start)) – \(Fmt.dayYear(stats.end))")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                StatTile(value: "\(stats.attackCount)", label: "Migrañas", icon: "bolt.fill")
                StatTile(value: "\(stats.migraineDays.count)", label: "Días con migraña", icon: "calendar")
                StatTile(value: "\(stats.medicationDays.count)", label: "Días con medicación", icon: "pills.fill", tint: Theme.violet)
                StatTile(value: "\(stats.freeDays)", label: "Días sin migraña", icon: "sun.max.fill", tint: .orange)
            }
            if stats.attackCount > 0 {
                Text("\(percent(stats.migraineDays.count, stats.totalDays))% de los días con migraña · intensidad media \(String(format: "%.1f", stats.averageIntensity))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private var frequencyCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            CardHeader(icon: "bolt.fill", title: "Frecuencia", detail: "Últimos 6 meses")
            Chart(monthly) { m in
                BarMark(x: .value("Mes", m.label), y: .value("Migrañas", m.count))
                    .foregroundStyle(Theme.rose.gradient)
                    .cornerRadius(6)
                    .annotation(position: .top) {
                        if m.count > 0 { Text("\(m.count)").font(.caption2.weight(.semibold)) }
                    }
            }
            .chartYAxis(.hidden)
            .frame(height: 150)
        }
        .card()
    }

    private var severityCard: some View {
        let maxCount = max(1, Severity.allCases.map { stats.count($0) }.max() ?? 1)
        let dominant = stats.dominantSeverity ?? .moderate
        return VStack(alignment: .leading, spacing: 14) {
            CardHeader(icon: "circle.circle.fill", title: "Gravedad",
                       detail: "Principalmente \(dominant.label.lowercased())s")
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(Severity.allCases) { s in
                    let n = stats.count(s)
                    VStack(spacing: 6) {
                        Text("\(n)").font(.headline)
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(s.color)
                            .frame(height: max(8, 90 * CGFloat(n) / CGFloat(maxCount)))
                        Text(s.label).font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
                VStack(spacing: 2) {
                    Text("\(percent(stats.count(dominant), stats.attackCount))%")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                    Text("\(dominant.label)s").font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
            .frame(height: 140, alignment: .bottom)
        }
        .card()
    }

    private var onsetCard: some View {
        let top = DayPart.allCases.max { stats.onsetCount($0) < stats.onsetCount($1) } ?? .morning
        return VStack(alignment: .leading, spacing: 14) {
            CardHeader(icon: "sunrise", title: "Comienzo", detail: "Generalmente por la \(top.label.lowercased())")
            HStack(spacing: 0) {
                ForEach(DayPart.allCases) { part in
                    VStack(spacing: 6) {
                        Text("\(percent(stats.onsetCount(part), stats.attackCount))%")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                        Label(part.label, systemImage: part.icon)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .card()
    }

    @ViewBuilder
    private var durationCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            CardHeader(icon: "clock", title: "Duración")
            if let avg = stats.averageDuration, let long = stats.longest, let short = stats.shortest {
                HStack(alignment: .top, spacing: 0) {
                    durationColumn(value: "~\(Fmt.hours(avg))", label: "Promedio", date: nil)
                    durationColumn(value: "~\(Fmt.hours(long.duration))", label: "Más larga", date: long.start)
                    durationColumn(value: "~\(Fmt.hours(short.duration))", label: "Más breve", date: short.start)
                }
            } else {
                Text("Todavía no hay migrañas terminadas en este período.")
                    .foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private func durationColumn(value: String, label: String, date: Date?) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.system(size: 26, weight: .bold, design: .rounded))
            Text(label).font(.subheadline)
            if let date { Text(Fmt.dayYear(date)).font(.caption).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity)
    }

    private var weekdayCard: some View {
        let counts = stats.weekdayCounts
        let top = counts.indices.max { counts[$0] < counts[$1] } ?? 0
        let weekdays = counts[0..<5].reduce(0, +)
        let names = ["lunes", "martes", "miércoles", "jueves", "viernes", "sábado", "domingo"]
        return VStack(alignment: .leading, spacing: 14) {
            CardHeader(icon: "calendar.day.timeline.left", title: "Días de la semana",
                       detail: "Más frecuente: \(names[top])")
            Chart {
                ForEach(0..<7, id: \.self) { i in
                    BarMark(x: .value("Día", Fmt.weekdayLetters[i]), y: .value("Migrañas", counts[i]))
                        .foregroundStyle(i == top ? Theme.rose : Theme.roseLight)
                        .cornerRadius(6)
                }
            }
            .chartYAxis(.hidden)
            .frame(height: 140)
            Text("\(percent(weekdays, stats.attackCount))% entre semana · \(percent(stats.attackCount - weekdays, stats.attackCount))% fin de semana")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .card()
    }

    private var locationCard: some View {
        let sides = stats.sideCounts
        let topSide = sides.max { $0.value < $1.value }?.key
        let front = stats.zoneGroups(back: false)
        let back = stats.zoneGroups(back: true)
        return VStack(alignment: .leading, spacing: 14) {
            CardHeader(icon: "brain.head.profile", title: "Localización",
                       detail: topSide.map { "Principalmente: \($0.label.lowercased())" })
            if sides.isEmpty {
                Text("No marcaste zonas de dolor en este período.").foregroundStyle(.secondary)
            } else {
                HStack(spacing: 16) {
                    VStack(spacing: 4) {
                        HeadMapView(face: .front, heat: stats.zoneCounts).frame(height: 170)
                        Text("Delante").font(.caption).foregroundStyle(.secondary)
                    }
                    VStack(spacing: 4) {
                        HeadMapView(face: .back, heat: stats.zoneCounts).frame(height: 170)
                        Text("Detrás").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                HStack(spacing: 0) {
                    ForEach(HeadSide.allCases, id: \.self) { side in
                        VStack(spacing: 2) {
                            Text("\(sides[side] ?? 0)").font(.title2.bold())
                            Text(side.label).font(.caption).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                if !front.isEmpty {
                    Text("Delante").font(.subheadline.weight(.semibold))
                    BarList(items: front)
                }
                if !back.isEmpty {
                    Text("Detrás").font(.subheadline.weight(.semibold))
                    BarList(items: back)
                }
            }
        }
        .card()
    }

    private var medsCard: some View {
        let meds = stats.medStats
        return VStack(alignment: .leading, spacing: 14) {
            CardHeader(icon: "pills.fill", title: "Medicamentos", tint: Theme.violet,
                       detail: stats.bestMed.map { "El más útil: \($0.name)" })
            if meds.isEmpty {
                Text("No registraste medicamentos en este período.").foregroundStyle(.secondary)
            } else {
                ForEach(meds) { m in
                    HStack(alignment: .center, spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(m.name).font(.headline)
                            Text(m.verdict).font(.caption).foregroundStyle(.secondary)
                            effectBar(m.helped, total: m.taken, color: Theme.violet, label: "Ayudó")
                            effectBar(m.partial, total: m.taken, color: Theme.violetLight, label: "Parcial")
                            effectBar(m.notHelped, total: m.taken, color: Color.secondary.opacity(0.35), label: "No ayudó")
                        }
                        VStack(spacing: 0) {
                            Text("\(m.taken)").font(.system(size: 30, weight: .bold, design: .rounded))
                            Text(m.taken == 1 ? "vez" : "veces").font(.caption).foregroundStyle(.secondary)
                        }
                        .frame(width: 64)
                    }
                    .padding(12)
                    .background(Theme.background, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
        }
        .card()
    }

    private func effectBar(_ n: Int, total: Int, color: Color, label: String) -> some View {
        HStack(spacing: 8) {
            GeometryReader { g in
                Capsule().fill(color)
                    .frame(width: max(6, g.size.width * CGFloat(n) / CGFloat(max(total, 1))))
            }
            .frame(height: 8)
            Text("\(n) \(label.lowercased())").font(.caption2).foregroundStyle(.secondary).frame(width: 80, alignment: .leading)
        }
    }

    private func tallyCard(icon: String, title: String, items: [CountItem]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            CardHeader(icon: icon, title: title,
                       detail: items.first.map { "Más frecuente: \($0.name.lowercased())" })
            if items.isEmpty {
                Text("Sin datos para este período.").foregroundStyle(.secondary)
            } else {
                BarList(items: items, total: stats.attackCount)
                Text("% de tus migrañas en las que aparece").font(.caption).foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private var notesCard: some View {
        let notes = stats.notes
        return VStack(alignment: .leading, spacing: 14) {
            CardHeader(icon: "pencil", title: "Notas", detail: "\(notes.count) \(notes.count == 1 ? "nota" : "notas")")
            if notes.isEmpty {
                Text("No escribiste notas en este período.").foregroundStyle(.secondary)
            } else {
                ForEach(notes) { e in
                    HStack(alignment: .top, spacing: 12) {
                        VStack(spacing: 2) {
                            Text("\(e.intensity)")
                                .font(.headline)
                                .foregroundStyle(e.severity.textColor)
                                .frame(width: 40, height: 40)
                                .background(e.severity.color, in: Circle())
                            Text(Fmt.day(e.start)).font(.caption2).foregroundStyle(.secondary)
                        }
                        Text(e.note).font(.subheadline)
                        Spacer(minLength: 0)
                    }
                }
            }
        }
        .card()
    }
}
