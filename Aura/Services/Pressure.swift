import Foundation
import CoreLocation
import SwiftUI

// Presión atmosférica a nivel del mar desde Open-Meteo (gratis, sin clave).
// https://open-meteo.com — datos bajo licencia CC BY 4.0.

struct PressurePoint: Identifiable, Hashable {
    let date: Date
    let hPa: Double
    var id: Date { date }
}

enum ChangeLevel: Int {
    case stable, moderate, severe
    var label: String {
        switch self {
        case .stable: return "Estable"
        case .moderate: return "Cambio moderado"
        case .severe: return "Cambio significativo"
        }
    }
}

struct DayPressure: Identifiable {
    let day: Date
    /// Diferencia entre el máximo y el mínimo del día (hPa).
    let range: Double
    /// Última lectura − primera lectura del día (hPa). Positivo = sube.
    let delta: Double
    var id: Date { day }

    static let moderateThreshold = 3.0
    static let severeThreshold = 5.0

    var level: ChangeLevel {
        if range >= Self.severeThreshold { return .severe }
        if range >= Self.moderateThreshold { return .moderate }
        return .stable
    }
    var rising: Bool { delta >= 0 }
}

enum PressureService {
    private struct Response: Decodable {
        struct Hourly: Decodable {
            let time: [String]
            let pressure_msl: [Double?]
        }
        let utc_offset_seconds: Int
        let hourly: Hourly
    }

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    /// Devuelve lecturas horarias entre dos fechas (incluye pronóstico hasta 15 días).
    static func fetch(lat: Double, lon: Double, from: Date, to: Date) async throws -> [PressurePoint] {
        let today = Date().startOfDay
        let forecastFloor = today.adding(days: -90)
        let from = from.startOfDay
        let to = min(to.startOfDay, today.adding(days: 15))
        var result: [Date: Double] = [:]

        if from < forecastFloor {
            let archiveEnd = min(to, forecastFloor.adding(days: -1))
            let pts = try await request(host: "archive-api.open-meteo.com", path: "/v1/archive",
                                        lat: lat, lon: lon, from: from, to: archiveEnd)
            for p in pts { result[p.date] = p.hPa }
        }
        let forecastStart = max(from, forecastFloor)
        if forecastStart <= to {
            let pts = try await request(host: "api.open-meteo.com", path: "/v1/forecast",
                                        lat: lat, lon: lon, from: forecastStart, to: to)
            for p in pts { result[p.date] = p.hPa }
        }
        return result.map { PressurePoint(date: $0.key, hPa: $0.value) }.sorted { $0.date < $1.date }
    }

    private static func request(host: String, path: String, lat: Double, lon: Double,
                                from: Date, to: Date) async throws -> [PressurePoint] {
        var comps = URLComponents()
        comps.scheme = "https"
        comps.host = host
        comps.path = path
        comps.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", lat)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", lon)),
            URLQueryItem(name: "hourly", value: "pressure_msl"),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "start_date", value: dayFormatter.string(from: from)),
            URLQueryItem(name: "end_date", value: dayFormatter.string(from: to)),
        ]
        guard let url = comps.url else { throw URLError(.badURL) }
        let (data, response) = try await URLSession.shared.data(from: url)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw URLError(.badServerResponse)
        }
        let decoded = try JSONDecoder().decode(Response.self, from: data)

        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.calendar = Calendar(identifier: .gregorian)
        parser.timeZone = TimeZone(secondsFromGMT: decoded.utc_offset_seconds)
        parser.dateFormat = "yyyy-MM-dd'T'HH:mm"

        var points: [PressurePoint] = []
        for (i, t) in decoded.hourly.time.enumerated() where i < decoded.hourly.pressure_msl.count {
            guard let v = decoded.hourly.pressure_msl[i], let d = parser.date(from: t) else { continue }
            points.append(PressurePoint(date: d, hPa: v))
        }
        return points
    }

    static func days(from points: [PressurePoint]) -> [DayPressure] {
        let grouped = Dictionary(grouping: points) { $0.date.startOfDay }
        return grouped.compactMap { day, pts in
            let sorted = pts.sorted { $0.date < $1.date }
            guard let first = sorted.first, let last = sorted.last, sorted.count >= 6 else { return nil }
            let values = sorted.map(\.hPa)
            return DayPressure(day: day,
                               range: (values.max() ?? 0) - (values.min() ?? 0),
                               delta: last.hPa - first.hPa)
        }
        .sorted { $0.day < $1.day }
    }
}

@MainActor
final class PressureModel: ObservableObject {
    @Published var points: [PressurePoint] = []
    @Published var days: [DayPressure] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    private var loadedKey: String?

    func load(lat: Double, lon: Double, from: Date, to: Date, force: Bool = false) async {
        let key = "\(lat),\(lon),\(from.startOfDay.timeIntervalSince1970),\(to.startOfDay.timeIntervalSince1970)"
        if !force && key == loadedKey && !points.isEmpty { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let pts = try await PressureService.fetch(lat: lat, lon: lon, from: from, to: to)
            points = pts
            days = PressureService.days(from: pts)
            loadedKey = key
        } catch is CancellationError {
            return
        } catch {
            errorMessage = "No se pudo obtener la presión. Revisa tu conexión."
        }
    }

    func current(at date: Date = Date()) -> PressurePoint? { points.last { $0.date <= date } }

    /// Cambio de presión en las últimas 3 horas.
    func trend3h(at date: Date = Date()) -> Double? {
        guard let now = current(at: date),
              let before = points.last(where: { $0.date <= date.addingTimeInterval(-3 * 3600) }) else { return nil }
        return now.hPa - before.hPa
    }

    func day(_ d: Date) -> DayPressure? { days.first { $0.day == d.startOfDay } }

    func points(on d: Date) -> [PressurePoint] {
        let s = d.startOfDay
        let e = s.adding(days: 1)
        return points.filter { $0.date >= s && $0.date <= e }
    }
}

/// Relación entre tus migrañas y los cambios de presión.
struct PressureSensitivity {
    var migraines = 0
    var withChange = 0
    var severeDays = 0
    var moderateDays = 0
    var migrainesSevere = 0
    var migrainesModerate = 0
    var severeDaysWithMigraine = 0
    var moderateDaysWithMigraine = 0
    var rising = 0
    var falling = 0

    init(episodes: [Episode], days: [DayPressure], from: Date, to: Date) {
        let past = days.filter { $0.day >= from.startOfDay && $0.day <= to.startOfDay }
        var byDay: [Date: DayPressure] = [:]
        for d in past { byDay[d.day] = d }

        let eps = episodes.filter { byDay[$0.start.startOfDay] != nil }
        migraines = eps.count
        let migraineDays = Set(eps.map { $0.start.startOfDay })

        for d in past {
            switch d.level {
            case .severe:
                severeDays += 1
                if migraineDays.contains(d.day) { severeDaysWithMigraine += 1 }
            case .moderate:
                moderateDays += 1
                if migraineDays.contains(d.day) { moderateDaysWithMigraine += 1 }
            case .stable:
                break
            }
        }
        for e in eps {
            guard let d = byDay[e.start.startOfDay], d.level != .stable else { continue }
            withChange += 1
            if d.level == .severe { migrainesSevere += 1 } else { migrainesModerate += 1 }
            if d.rising { rising += 1 } else { falling += 1 }
        }
    }

    var changeDays: Int { severeDays + moderateDays }
    var percentWithChange: Int { percent(withChange, migraines) }
    var severeSensitivity: Int { percent(severeDaysWithMigraine, severeDays) }
    var moderateSensitivity: Int { percent(moderateDaysWithMigraine, moderateDays) }
}

// MARK: - Ubicación

@MainActor
final class LocationProvider: NSObject, CLLocationManagerDelegate {
    static let shared = LocationProvider()
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation?, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func current() async -> CLLocation? {
        guard continuation == nil else { return nil }
        return await withCheckedContinuation { cont in
            continuation = cont
            switch manager.authorizationStatus {
            case .notDetermined: manager.requestWhenInUseAuthorization()
            case .denied, .restricted: finish(nil)
            default: manager.requestLocation()
            }
        }
    }

    private func finish(_ location: CLLocation?) {
        continuation?.resume(returning: location)
        continuation = nil
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard self.continuation != nil else { return }
            switch self.manager.authorizationStatus {
            case .authorizedWhenInUse, .authorizedAlways: self.manager.requestLocation()
            case .denied, .restricted: self.finish(nil)
            default: break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let location = locations.last
        Task { @MainActor in self.finish(location) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.finish(nil) }
    }
}

enum PressureLocation {
    static func useCurrent() async -> Bool {
        guard let loc = await LocationProvider.shared.current() else { return false }
        let placemark = try? await CLGeocoder().reverseGeocodeLocation(loc, preferredLocale: Fmt.locale).first
        save(lat: loc.coordinate.latitude, lon: loc.coordinate.longitude,
             name: placemark?.locality ?? placemark?.name ?? "Mi ubicación")
        return true
    }

    static func search(_ query: String) async -> Bool {
        guard let placemark = try? await CLGeocoder().geocodeAddressString(query).first,
              let loc = placemark.location else { return false }
        save(lat: loc.coordinate.latitude, lon: loc.coordinate.longitude,
             name: placemark.locality ?? placemark.name ?? query)
        return true
    }

    static func save(lat: Double, lon: Double, name: String) {
        let d = UserDefaults.standard
        d.set(lat, forKey: "pressureLat")
        d.set(lon, forKey: "pressureLon")
        d.set(name, forKey: "pressureCity")
        d.set(true, forKey: "hasPressureLocation")
    }
}
