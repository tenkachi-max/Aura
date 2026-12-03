import Foundation

struct CountItem: Identifiable {
    let name: String
    let count: Int
    var id: String { name }
}

struct MedStat: Identifiable {
    let name: String
    var taken = 0
    var helped = 0
    var partial = 0
    var notHelped = 0
    var id: String { name }

    var rated: Int { helped + partial + notHelped }

    var score: Double {
        rated == 0 ? -1 : (Double(helped) + 0.5 * Double(partial)) / Double(rated)
    }

    var verdict: String {
        guard rated > 0 else { return "Sin datos" }
        if Double(helped) / Double(rated) >= 0.6 { return "Ayudó en gran medida" }
        if Double(notHelped) / Double(rated) >= 0.6 { return "En gran medida no ayudó" }
        return "Ayudó parcialmente"
    }
}

struct MonthCount: Identifiable {
    let month: Date
    let count: Int
    var id: Date { month }
    var label: String { Fmt.monthShort(month) }

    static func recent(_ episodes: [Episode], months: Int = 6) -> [MonthCount] {
        let current = Date().startOfMonth
        return (0..<months).reversed().map { i in
            let m = current.adding(months: -i)
            let next = m.adding(months: 1)
            return MonthCount(month: m, count: episodes.filter { $0.start >= m && $0.start < next }.count)
        }
    }
}

enum DayPart: CaseIterable, Identifiable {
    case morning, afternoon, night
    var id: Self { self }
    var label: String {
        switch self {
        case .morning: return "Mañana"
        case .afternoon: return "Tarde"
        case .night: return "Noche"
        }
    }
    var icon: String {
        switch self {
        case .morning: return "sunrise.fill"
        case .afternoon: return "sun.max.fill"
        case .night: return "moon.stars.fill"
        }
    }
    static func of(_ date: Date) -> DayPart {
        let h = Calendar.current.component(.hour, from: date)
        if (5..<12).contains(h) { return .morning }
        if (12..<19).contains(h) { return .afternoon }
        return .night
    }
}

/// Mapa rápido día → gravedad máxima y días con medicación.
struct DayIndex {
    var severity: [Date: Severity] = [:]
    var medDays: Set<Date> = []
    var medCount: [Date: Int] = [:]

    init(episodes: [Episode], logs: [DayLog]) {
        for e in episodes {
            for d in e.dayKeys {
                if let current = severity[d], current >= e.severity { continue }
                severity[d] = e.severity
            }
            let meds = e.meds.count
            if meds > 0 {
                let d = e.start.startOfDay
                medDays.insert(d)
                medCount[d, default: 0] += meds
            }
        }
        for log in logs where !log.meds.isEmpty {
            let d = log.date.startOfDay
            medDays.insert(d)
            medCount[d, default: 0] += log.meds.count
        }
    }
}

/// Todas las estadísticas de un período.
struct ReportStats {
    let start: Date
    let end: Date
    let episodes: [Episode]
    let totalDays: Int
    let migraineDays: Set<Date>
    let medicationDays: Set<Date>

    init(episodes all: [Episode], dayLogs: [DayLog], start: Date, end: Date) {
        let s = start.startOfDay
        let e = max(end.startOfDay, s)
        let endExclusive = e.adding(days: 1)
        let eps = all
            .filter { $0.start < endExclusive && $0.effectiveEnd >= s }
            .sorted { $0.start < $1.start }

        var mdays = Set<Date>()
        for ep in eps {
            for d in ep.dayKeys where d >= s && d <= e { mdays.insert(d) }
        }
        var meds = Set<Date>()
        for ep in eps where !ep.meds.isEmpty { meds.insert(ep.start.startOfDay) }
        for log in dayLogs where !log.meds.isEmpty {
            let d = log.date.startOfDay
            if d >= s && d <= e { meds.insert(d) }
        }

        self.start = s
        self.end = e
        self.episodes = eps
        self.totalDays = s.days(to: e) + 1
        self.migraineDays = mdays
        self.medicationDays = meds
    }

    var attackCount: Int { episodes.count }
    var freeDays: Int { max(0, totalDays - migraineDays.count) }

    func count(_ s: Severity) -> Int { episodes.filter { $0.severity == s }.count }

    var dominantSeverity: Severity? {
        guard attackCount > 0 else { return nil }
        return Severity.allCases.max { count($0) < count($1) }
    }

    var averageIntensity: Double {
        episodes.isEmpty ? 0 : Double(episodes.map(\.intensity).reduce(0, +)) / Double(episodes.count)
    }

    func onsetCount(_ part: DayPart) -> Int { episodes.filter { DayPart.of($0.start) == part }.count }

    var finished: [Episode] { episodes.filter { !$0.isOngoing } }

    var averageDuration: TimeInterval? {
        let f = finished
        guard !f.isEmpty else { return nil }
        return f.map(\.duration).reduce(0, +) / Double(f.count)
    }

    var longest: Episode? { finished.max { $0.duration < $1.duration } }
    var shortest: Episode? { finished.min { $0.duration < $1.duration } }

    /// Lunes = índice 0.
    var weekdayCounts: [Int] {
        var c = Array(repeating: 0, count: 7)
        for e in episodes { c[e.start.mondayIndex] += 1 }
        return c
    }

    var sideCounts: [HeadSide: Int] {
        var c: [HeadSide: Int] = [:]
        for e in episodes { if let s = e.side { c[s, default: 0] += 1 } }
        return c
    }

    var zoneCounts: [String: Int] {
        var c: [String: Int] = [:]
        for e in episodes { for z in Set(e.zones) { c[z, default: 0] += 1 } }
        return c
    }

    /// Conteo por zona agrupada (sin lado). Cada migraña cuenta una vez por grupo.
    func zoneGroups(back: Bool) -> [CountItem] {
        var c: [String: Int] = [:]
        for e in episodes {
            let groups = Set(e.zones.compactMap { HeadZone.zone($0) }
                .filter { back ? $0.isBackOnly || $0.id == "neck" : !$0.isBackOnly }
                .map(\.group))
            for g in groups { c[g, default: 0] += 1 }
        }
        return c.map { CountItem(name: $0.key, count: $0.value) }.sorted { $0.count > $1.count }
    }

    var medStats: [MedStat] {
        var dict: [String: MedStat] = [:]
        for e in episodes {
            for m in e.meds {
                var s = dict[m.displayName] ?? MedStat(name: m.displayName)
                s.taken += 1
                switch m.effect {
                case .helped: s.helped += 1
                case .partial: s.partial += 1
                case .notHelped: s.notHelped += 1
                case .unknown: break
                }
                dict[m.displayName] = s
            }
        }
        return dict.values.sorted { $0.taken > $1.taken }
    }

    var bestMed: MedStat? {
        medStats.filter { $0.rated > 0 }.max { $0.score < $1.score }
    }

    func tally(_ keyPath: KeyPath<Episode, [String]>) -> [CountItem] {
        var c: [String: Int] = [:]
        for e in episodes { for item in Set(e[keyPath: keyPath]) { c[item, default: 0] += 1 } }
        return c.map { CountItem(name: $0.key, count: $0.value) }
            .sorted { $0.count == $1.count ? $0.name < $1.name : $0.count > $1.count }
    }

    var notes: [Episode] {
        episodes.filter { !$0.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}
