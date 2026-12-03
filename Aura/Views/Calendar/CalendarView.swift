import SwiftUI
import SwiftData

struct DaySelection: Identifiable {
    let date: Date
    var id: Date { date }
}

struct CalendarView: View {
    @Query(sort: \Episode.start, order: .reverse) private var episodes: [Episode]
    @Query private var dayLogs: [DayLog]
    @State private var selectedDay: DaySelection?
    @State private var showList = false

    private var months: [Date] {
        let current = Date().startOfMonth
        let earliest = episodes.last?.start.startOfMonth ?? current
        var m = min(earliest, current.adding(months: -11))
        var list: [Date] = []
        while m <= current {
            list.append(m)
            m = m.adding(months: 1)
        }
        return list
    }

    var body: some View {
        let index = DayIndex(episodes: episodes, logs: dayLogs)
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(Array(Fmt.weekdayLetters.enumerated()), id: \.offset) { i, letter in
                        Text(letter)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(i == Date().mondayIndex ? Theme.rose : Color.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

                Divider()

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 30) {
                            ForEach(months, id: \.self) { month in
                                MonthGrid(month: month, index: index) { selectedDay = DaySelection(date: $0) }
                                    .id(month)
                            }
                            legend
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                    }
                    .onAppear { proxy.scrollTo(Date().startOfMonth, anchor: .bottom) }
                }
            }
            .background(Theme.background)
            .navigationTitle("Calendario")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showList = true } label: { Image(systemName: "list.bullet") }
                        .accessibilityLabel("Ver todas las migrañas")
                }
            }
            .sheet(item: $selectedDay) { day in
                DayDetailView(date: day.date)
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showList) { EpisodeListView() }
        }
    }

    private var legend: some View {
        HStack(spacing: 14) {
            ForEach(Severity.allCases) { s in
                HStack(spacing: 6) {
                    Circle().fill(s.color).frame(width: 12, height: 12)
                    Text(s.label)
                }
            }
            HStack(spacing: 6) {
                Circle().fill(Theme.violet).frame(width: 6, height: 6)
                Text("Medicación")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
    }
}

struct MonthGrid: View {
    let month: Date
    let index: DayIndex
    var onSelect: (Date) -> Void

    var body: some View {
        let count = Calendar.current.range(of: .day, in: .month, for: month)?.count ?? 30
        let days = (0..<count).map { month.adding(days: $0) }
        let cells: [Date?] = Array(repeating: nil, count: month.mondayIndex) + days.map { Optional($0) }
        let migraineDays = days.filter { index.severity[$0] != nil }.count

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(Fmt.monthYear(month)).font(.title3.bold())
                Spacer()
                if migraineDays > 0 {
                    Text("\(migraineDays) \(migraineDays == 1 ? "día" : "días") con migraña")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Theme.rose)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 6) {
                ForEach(cells.indices, id: \.self) { i in
                    if let d = cells[i] {
                        DayCell(date: d, severity: index.severity[d], hasMeds: index.medDays.contains(d)) { onSelect(d) }
                    } else {
                        Color.clear.frame(height: 44)
                    }
                }
            }
        }
    }
}

struct DayCell: View {
    let date: Date
    let severity: Severity?
    let hasMeds: Bool
    let action: () -> Void

    var body: some View {
        let isToday = date.isToday
        let isFuture = date > Date()
        Button(action: action) {
            Text("\(Calendar.current.component(.day, from: date))")
                .font(.system(size: 17, weight: isToday ? .bold : .regular, design: .rounded))
                .foregroundStyle(severity?.textColor ?? (isToday ? Theme.rose : (isFuture ? Color.secondary : Color.primary)))
                .frame(width: 40, height: 40)
                .background(Circle().fill(severity?.color ?? Color.clear))
                .overlay(alignment: .bottom) {
                    if hasMeds {
                        Circle().fill(Theme.violet).frame(width: 6, height: 6).offset(y: 5)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
    }
}

// MARK: - Detalle de un día

struct DayDetailView: View {
    let date: Date
    @Query(sort: \Episode.start) private var episodes: [Episode]
    @Query private var logs: [DayLog]
    @State private var editing: EditorRequest?
    @State private var showDayLog = false

    private var dayEpisodes: [Episode] { episodes.filter { $0.dayKeys.contains(date.startOfDay) } }
    private var log: DayLog? { logs.first { $0.date.startOfDay == date.startOfDay } }

    private var defaultStart: Date {
        date.isToday ? Date() : (Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: date) ?? date)
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Migrañas") {
                    if dayEpisodes.isEmpty {
                        Text("Sin migrañas este día").foregroundStyle(.secondary)
                    }
                    ForEach(dayEpisodes) { e in
                        Button { editing = EditorRequest(episode: e) } label: { EpisodeRow(episode: e) }
                            .buttonStyle(.plain)
                    }
                    Button {
                        editing = EditorRequest(episode: nil, date: defaultStart)
                    } label: {
                        Label("Registrar migraña", systemImage: "bolt.fill")
                    }
                }
                Section("Medicación y notas") {
                    if let log {
                        if !log.meds.isEmpty {
                            Label(log.meds.map(\.displayName).joined(separator: ", "), systemImage: "pills.fill")
                        }
                        if !log.note.isEmpty { Text(log.note) }
                    }
                    Button { showDayLog = true } label: {
                        Label(log == nil ? "Añadir medicación o nota" : "Editar registro del día", systemImage: "square.and.pencil")
                    }
                }
            }
            .navigationTitle(Fmt.capitalized(Fmt.dayLong(date)))
            .navigationBarTitleDisplayMode(.inline)
            .fullScreenCover(item: $editing) { req in
                LogEpisodeView(episode: req.episode, defaultStart: req.date)
            }
            .sheet(isPresented: $showDayLog) { DayLogSheet(date: date) }
        }
    }
}

// MARK: - Lista de todas las migrañas

struct EpisodeListView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Episode.start, order: .reverse) private var episodes: [Episode]
    @State private var editing: EditorRequest?

    private struct MonthGroup: Identifiable {
        let month: Date
        let items: [Episode]
        var id: Date { month }
    }

    private var groups: [MonthGroup] {
        Dictionary(grouping: episodes) { $0.start.startOfMonth }
            .map { MonthGroup(month: $0.key, items: $0.value.sorted { $0.start > $1.start }) }
            .sorted { $0.month > $1.month }
    }

    var body: some View {
        NavigationStack {
            List {
                if episodes.isEmpty {
                    ContentUnavailableView("Sin migrañas", systemImage: "bolt.slash",
                                           description: Text("Las migrañas que registres aparecerán aquí."))
                }
                ForEach(groups) { group in
                    Section(Fmt.monthYear(group.month)) {
                        ForEach(group.items) { e in
                            Button { editing = EditorRequest(episode: e) } label: { EpisodeRow(episode: e) }
                                .buttonStyle(.plain)
                        }
                        .onDelete { offsets in
                            for i in offsets { EpisodeActions.delete(group.items[i], context: context) }
                        }
                    }
                }
            }
            .navigationTitle("Todas las migrañas")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Listo") { dismiss() } }
            }
            .fullScreenCover(item: $editing) { req in
                LogEpisodeView(episode: req.episode, defaultStart: req.date)
            }
        }
    }
}
