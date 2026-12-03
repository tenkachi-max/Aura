import Foundation
import SwiftData
import SwiftUI

// Todos los modelos tienen valores por defecto y ninguna restricción única,
// como exige la sincronización de SwiftData con iCloud (CloudKit).

// MARK: - Codificación de listas

enum ListCoding {
    static func decode(_ raw: String) -> [String] {
        raw.split(separator: "|").map { String($0) }.filter { !$0.isEmpty }
    }
    static func encode(_ list: [String]) -> String {
        list.map { $0.replacingOccurrences(of: "|", with: "/") }.joined(separator: "|")
    }
}

// MARK: - Medicamentos

enum MedEffect: String, Codable, CaseIterable, Identifiable {
    case helped, partial, notHelped, unknown
    var id: String { rawValue }
    var label: String {
        switch self {
        case .helped: return "Ayudó"
        case .partial: return "Parcial"
        case .notHelped: return "No ayudó"
        case .unknown: return "Sin datos"
        }
    }
    static let rated: [MedEffect] = [.helped, .partial, .notHelped]
}

struct MedDose: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var dose: String = ""
    var effect: MedEffect = .unknown
    var displayName: String { dose.isEmpty ? name : "\(name) \(dose)" }
}

enum MedCoding {
    static func decode(_ data: Data?) -> [MedDose] {
        guard let data else { return [] }
        return (try? JSONDecoder().decode([MedDose].self, from: data)) ?? []
    }
    static func encode(_ meds: [MedDose]) -> Data? {
        meds.isEmpty ? nil : try? JSONEncoder().encode(meds)
    }
}

// MARK: - Gravedad

enum Severity: Int, CaseIterable, Identifiable, Comparable {
    case mild = 1, moderate = 2, severe = 3

    var id: Int { rawValue }

    init(intensity: Int) {
        if intensity <= 3 { self = .mild }
        else if intensity <= 6 { self = .moderate }
        else { self = .severe }
    }

    var label: String {
        switch self {
        case .mild: return "Leve"
        case .moderate: return "Moderada"
        case .severe: return "Severa"
        }
    }

    var color: Color {
        switch self {
        case .mild: return Theme.mild
        case .moderate: return Theme.moderate
        case .severe: return Theme.severe
        }
    }

    var textColor: Color { self == .mild ? Theme.severe : .white }

    /// Valor que se guarda cuando se usa la escala de 3 puntos.
    var representativeIntensity: Int {
        switch self {
        case .mild: return 2
        case .moderate: return 5
        case .severe: return 8
        }
    }

    static func < (a: Severity, b: Severity) -> Bool { a.rawValue < b.rawValue }
}

// MARK: - Migraña

@Model
final class Episode {
    var uuid: UUID = UUID()
    var start: Date = Date()
    var end: Date? = nil
    var intensity: Int = 5
    var zonesRaw: String = ""
    var symptomsRaw: String = ""
    var triggersRaw: String = ""
    var reliefRaw: String = ""
    var medsData: Data? = nil
    var note: String = ""
    var healthSampleID: String? = nil
    var createdAt: Date = Date()

    init(start: Date = Date()) {
        self.start = start
    }

    var zones: [String] {
        get { ListCoding.decode(zonesRaw) }
        set { zonesRaw = ListCoding.encode(newValue) }
    }
    var symptoms: [String] {
        get { ListCoding.decode(symptomsRaw) }
        set { symptomsRaw = ListCoding.encode(newValue) }
    }
    var triggers: [String] {
        get { ListCoding.decode(triggersRaw) }
        set { triggersRaw = ListCoding.encode(newValue) }
    }
    var relief: [String] {
        get { ListCoding.decode(reliefRaw) }
        set { reliefRaw = ListCoding.encode(newValue) }
    }
    var meds: [MedDose] {
        get { MedCoding.decode(medsData) }
        set { medsData = MedCoding.encode(newValue) }
    }

    var isOngoing: Bool { end == nil }
    var effectiveEnd: Date { max(end ?? Date(), start) }
    var duration: TimeInterval { effectiveEnd.timeIntervalSince(start) }
    var severity: Severity { Severity(intensity: intensity) }
    var side: HeadSide? { HeadZone.side(for: zones) }

    /// Cada día de calendario que toca la migraña (máximo 31).
    var dayKeys: [Date] {
        let first = start.startOfDay
        let lastMoment = max(start, effectiveEnd.addingTimeInterval(-1))
        let last = lastMoment.startOfDay
        var days: [Date] = []
        var d = first
        while d <= last && days.count < 31 {
            days.append(d)
            d = d.adding(days: 1)
        }
        return days
    }
}

// MARK: - Registro de un día (medicación sin migraña, notas)

@Model
final class DayLog {
    var uuid: UUID = UUID()
    var date: Date = Date()
    var medsData: Data? = nil
    var note: String = ""

    init(date: Date) {
        self.date = Calendar.current.startOfDay(for: date)
    }

    var meds: [MedDose] {
        get { MedCoding.decode(medsData) }
        set { medsData = MedCoding.encode(newValue) }
    }
}

// MARK: - Cuestionario MIDAS

@Model
final class MidasResult {
    var uuid: UUID = UUID()
    var date: Date = Date()
    var answersRaw: String = ""
    var headacheDays: Int = 0
    var painLevel: Int = 0

    init(answers: [Int], headacheDays: Int, painLevel: Int) {
        self.answersRaw = answers.map(String.init).joined(separator: ",")
        self.headacheDays = headacheDays
        self.painLevel = painLevel
    }

    var answers: [Int] { answersRaw.split(separator: ",").compactMap { Int($0) } }
    var score: Int { answers.reduce(0, +) }
}

struct MidasGrade {
    let score: Int
    var roman: String {
        switch score {
        case ...5: return "I"
        case 6...10: return "II"
        case 11...20: return "III"
        default: return "IV"
        }
    }
    var label: String {
        switch score {
        case ...5: return "Poca o ninguna discapacidad"
        case 6...10: return "Discapacidad leve"
        case 11...20: return "Discapacidad moderada"
        default: return "Discapacidad severa"
        }
    }
    var color: Color {
        switch score {
        case ...5: return .green
        case 6...10: return Theme.moderate
        case 11...20: return Theme.rose
        default: return Theme.severe
        }
    }
}

// MARK: - Medicamentos guardados

@Model
final class SavedMedication {
    var uuid: UUID = UUID()
    var name: String = ""
    var dose: String = ""
    var createdAt: Date = Date()

    init(name: String, dose: String) {
        self.name = name
        self.dose = dose
    }

    var displayName: String { dose.isEmpty ? name : "\(name) \(dose)" }
}

enum AppSchema {
    static let models: [any PersistentModel.Type] = [Episode.self, DayLog.self, MidasResult.self, SavedMedication.self]
}
