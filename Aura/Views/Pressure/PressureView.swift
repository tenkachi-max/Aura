import SwiftUI
import SwiftData
import Charts

struct PressureView: View {
    @AppStorage("hasPressureLocation") private var hasLocation = false
    @AppStorage("pressureLat") private var lat = 0.0
    @AppStorage("pressureLon") private var lon = 0.0
    @AppStorage("pressureCity") private var city = ""
    @Query(sort: \Episode.start) private var episodes: [Episode]
    @StateObject private var model = PressureModel()
    @State private var showLocation = false
    @State private var month = Date().startOfMonth

    private let historyDays = 90

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if !hasLocation {
                    VStack(alignment: .leading, spacing: 14) {
                        CloudBadge()
                        Text("Descubre si la presión te afecta").font(.title3.bold())
                        Text("Aura compara tus migrañas con los cambios de presión atmosférica de tu ciudad y te avisa de los días con cambios fuertes.")
                            .foregroundStyle(.secondary)
                        LocationPicker()
                    }
                    .card()
                } else {
                    nowCard
                    forecastCard
                    sensitivityCard
                    monthCard
                    Button {
                        showLocation = true
                    } label: {
                        Label("Cambiar ubicación (\(city))", systemImage: "location")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .padding(.top, 4)
                }
                Link("Datos meteorológicos: Open-Meteo.com (CC BY 4.0)",
                     destination: URL(string: "https://open-meteo.com/")!)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .navigationTitle("Presión")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if hasLocation {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await reload(force: true) }
                    } label: { Image(systemName: "arrow.clockwise") }
                        .disabled(model.isLoading)
                }
            }
        }
        .sheet(isPresented: $showLocation) {
            NavigationStack {
                Form {
                    Section {
                        LocationPicker { showLocation = false }
                    } footer: {
                        Text("La ubicación solo se usa para pedir la presión de tu zona. No se guarda en ningún servidor.")
                    }
                }
                .navigationTitle("Ubicación")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cerrar") { showLocation = false } }
                }
            }
            .presentationDetents([.medium])
        }
        .task(id: "\(lat),\(lon),\(hasLocation)") { await reload(force: false) }
        .refreshable { await reload(force: true) }
    }

    private func reload(force: Bool) async {
        guard hasLocation else { return }
        await model.load(lat: lat, lon: lon, from: Date().adding(days: -historyDays),
                         to: Date().adding(days: 7), force: force)
    }

    // MARK: Ahora

    private var nowCard: some View {
        let current = model.current()
        let trend = model.trend3h()
        let today = model.day(Date())
        return VStack(alignment: .leading, spacing: 12) {
            CardHeader(icon: "gauge.with.dots.needle.50percent", title: "Ahora en \(city)")
            if let current {
                HStack(alignment: .center, spacing: 18) {
                    PressureGauge(value: current.hPa).frame(width: 150, height: 96)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(Int(current.hPa.rounded())) hPa")
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                        if let trend {
                            Label(trendText(trend), systemImage: trend >= 1 ? "arrow.up.right" : (trend <= -1 ? "arrow.down.right" : "arrow.right"))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        if let today {
                            Pill(text: "Hoy: \(today.level.label.lowercased())",
                                 color: levelColor(today.level).opacity(0.2), textColor: .primary)
                        }
                    }
                }
            } else if model.isLoading {
                ProgressView().frame(maxWidth: .infinity, minHeight: 90)
            } else if let error = model.errorMessage {
                Text(error).foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private func trendText(_ t: Double) -> String {
        let v = String(format: "%.1f", abs(t))
        if t >= 1 { return "Sube \(v) hPa en 3 h" }
        if t <= -1 { return "Baja \(v) hPa en 3 h" }
        return "Estable en las últimas 3 h"
    }

    // MARK: Pronóstico

    private var forecastCard: some View {
        let now = Date()
        let end = now.startOfDay.adding(days: 7)
        let upcoming = model.points.filter { $0.date >= now.addingTimeInterval(-6 * 3600) && $0.date <= end }
        let values = upcoming.map(\.hPa)
        let lo = (values.min() ?? 1000) - 2
        let hi = (values.max() ?? 1020) + 2
        let nextDays = model.days.filter { $0.day >= now.startOfDay && $0.day < end }
        return VStack(alignment: .leading, spacing: 14) {
            CardHeader(icon: "chart.xyaxis.line", title: "Próximos 7 días", tint: Theme.violet)
            if upcoming.isEmpty {
                Text(model.isLoading ? "Cargando…" : "Sin datos de pronóstico.").foregroundStyle(.secondary)
            } else {
                Chart {
                    ForEach(upcoming) { p in
                        AreaMark(x: .value("Hora", p.date), yStart: .value("Mín", lo), yEnd: .value("hPa", p.hPa))
                            .foregroundStyle(Theme.violet.opacity(0.12))
                            .interpolationMethod(.catmullRom)
                        LineMark(x: .value("Hora", p.date), y: .value("hPa", p.hPa))
                            .foregroundStyle(Theme.violet)
                            .interpolationMethod(.catmullRom)
                    }
                    RuleMark(x: .value("Ahora", now))
                        .foregroundStyle(Theme.rose)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                .chartYScale(domain: lo...hi)
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisGridLine()
                        AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
                    }
                }
                .frame(height: 170)

                VStack(spacing: 8) {
                    ForEach(nextDays) { d in
                        HStack {
                            Text(d.day.isToday ? "Hoy" : Fmt.capitalized(Fmt.dayLong(d.day)))
                                .font(.subheadline)
                            Spacer()
                            Image(systemName: d.rising ? "arrow.up" : "arrow.down")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(String(format: "%.1f hPa", d.range))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Circle().fill(levelColor(d.level)).frame(width: 10, height: 10)
                        }
                    }
                }
                Text("Cambio moderado: ≥ 3 hPa en el día · Significativo: ≥ 5 hPa")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .card()
    }

    // MARK: Sensibilidad

    private var sensitivityCard: some View {
        let s = PressureSensitivity(episodes: episodes, days: model.days,
                                    from: Date().adding(days: -historyDays), to: Date())
        return VStack(alignment: .leading, spacing: 14) {
            CardHeader(icon: "brain.head.profile", title: "Tu sensibilidad", detail: "Últimos \(historyDays) días")
            if s.migraines == 0 {
                Text("Cuando registres migrañas, aquí verás si coinciden con cambios de presión.")
                    .foregroundStyle(.secondary)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(s.percentWithChange)%")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.rose)
                    Text("de tus migrañas (\(s.withChange) de \(s.migraines)) empezaron un día con cambio de presión")
                        .font(.subheadline)
                }
                HStack(spacing: 10) {
                    sensitivityTile(value: s.severeSensitivity, title: "Días con cambio significativo",
                                    detail: "\(s.severeDaysWithMigraine) de \(s.severeDays) con migraña",
                                    color: levelColor(.severe))
                    sensitivityTile(value: s.moderateSensitivity, title: "Días con cambio moderado",
                                    detail: "\(s.moderateDaysWithMigraine) de \(s.moderateDays) con migraña",
                                    color: levelColor(.moderate))
                }
                if s.withChange > 0 {
                    Text("Con presión subiendo: \(s.rising) · bajando: \(s.falling)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Text(conclusion(s)).font(.subheadline)
            }
        }
        .card()
    }

    private func sensitivityTile(value: Int, title: String, detail: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(value)%").font(.title2.bold())
            Text(title).font(.caption.weight(.semibold))
            Text(detail).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func conclusion(_ s: PressureSensitivity) -> String {
        guard s.migraines >= 4 else { return "Aún hay pocos datos. La relación será más clara con más registros." }
        let baseline = percent(s.changeDays, max(1, model.days.filter { $0.day <= Date() }.count))
        if s.percentWithChange >= baseline + 20 { return "Tus migrañas parecen coincidir con los cambios de presión más de lo esperado." }
        if s.percentWithChange <= baseline { return "Por ahora no se ve una relación clara con la presión." }
        return "Hay una posible relación con la presión; sigue registrando para confirmarla."
    }

    // MARK: Calendario de presión

    private var monthCard: some View {
        let count = Calendar.current.range(of: .day, in: .month, for: month)?.count ?? 30
        let days = (0..<count).map { month.adding(days: $0) }
        let cells: [Date?] = Array(repeating: nil, count: month.mondayIndex) + days.map { Optional($0) }
        let migraineDays = Set(episodes.map { $0.start.startOfDay })
        let earliest = Date().adding(days: -historyDays).startOfMonth
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button { month = month.adding(months: -1) } label: { Image(systemName: "chevron.left") }
                    .disabled(month <= earliest)
                Spacer()
                Text(Fmt.monthYear(month)).font(.headline)
                Spacer()
                Button { month = month.adding(months: 1) } label: { Image(systemName: "chevron.right") }
                    .disabled(month >= Date().startOfMonth)
            }
            .buttonStyle(.borderless)
            HStack(spacing: 0) {
                ForEach(Fmt.weekdayLetters, id: \.self) { l in
                    Text(l).font(.caption2.weight(.semibold)).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 6) {
                ForEach(cells.indices, id: \.self) { i in
                    if let d = cells[i] {
                        let level = model.day(d)?.level
                        Text("\(Calendar.current.component(.day, from: d))")
                            .font(.subheadline.monospacedDigit())
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(level.map { levelColor($0).opacity($0 == .stable ? 0 : 0.35) } ?? Color.clear))
                            .overlay {
                                if migraineDays.contains(d) {
                                    Circle().stroke(Theme.rose, lineWidth: 2)
                                }
                            }
                            .foregroundStyle(d > Date() ? Color.secondary : Color.primary)
                            .frame(maxWidth: .infinity)
                    } else {
                        Color.clear.frame(height: 34)
                    }
                }
            }
            HStack(spacing: 12) {
                legendDot(levelColor(.moderate).opacity(0.35), "Moderado")
                legendDot(levelColor(.severe).opacity(0.35), "Significativo")
                HStack(spacing: 5) {
                    Circle().stroke(Theme.rose, lineWidth: 2).frame(width: 10, height: 10)
                    Text("Migraña")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .card()
    }

    private func legendDot(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(text)
        }
    }

    private func levelColor(_ level: ChangeLevel) -> Color {
        switch level {
        case .stable: return .green
        case .moderate: return .orange
        case .severe: return Theme.severe
        }
    }
}

/// Indicador semicircular de 970 a 1050 hPa.
struct PressureGauge: View {
    let value: Double
    private let minV = 970.0
    private let maxV = 1050.0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let radius = min(w / 2, geo.size.height) - 8
            let center = CGPoint(x: w / 2, y: radius + 8)
            let fraction = min(max((value - minV) / (maxV - minV), 0), 1)
            let angle = Angle.degrees(180 + 180 * fraction)
            ZStack {
                Path { p in
                    p.addArc(center: center, radius: radius, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
                }
                .stroke(AngularGradient(colors: [Theme.violet, Theme.violetLight, Theme.roseLight, Theme.rose],
                                        center: UnitPoint(x: 0.5, y: center.y / max(geo.size.height, 1)),
                                        startAngle: .degrees(180), endAngle: .degrees(360)),
                        style: StrokeStyle(lineWidth: 12, lineCap: .round))
                Path { p in
                    p.move(to: center)
                    p.addLine(to: CGPoint(x: center.x + cos(angle.radians) * (radius - 14),
                                          y: center.y + sin(angle.radians) * (radius - 14)))
                }
                .stroke(Color.primary, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                Circle().fill(Color.primary).frame(width: 10, height: 10).position(center)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Presión \(Int(value.rounded())) hectopascales")
    }
}

/// Buscador de ciudad o ubicación actual.
struct LocationPicker: View {
    var onDone: (() -> Void)? = nil
    @State private var query = ""
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                run { await PressureLocation.useCurrent() }
            } label: {
                Label("Usar mi ubicación actual", systemImage: "location.fill")
            }
            .buttonStyle(.borderless)
            .disabled(busy)

            HStack {
                TextField("Buscar ciudad", text: $query)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.search)
                    .onSubmit(search)
                Button("Buscar", action: search)
                    .buttonStyle(.borderless)
                    .disabled(busy || query.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(10)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            if busy { ProgressView() }
            if let message {
                Text(message).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private func search() {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        run { await PressureLocation.search(q) }
    }

    private func run(_ action: @escaping () async -> Bool) {
        busy = true
        message = nil
        Task { @MainActor in
            let ok = await action()
            busy = false
            if ok {
                onDone?()
            } else {
                message = "No se pudo obtener la ubicación. Revisa el permiso de ubicación o escribe tu ciudad."
            }
        }
    }
}
