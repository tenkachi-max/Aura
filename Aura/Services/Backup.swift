import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

// Copia manual en JSON, además de la sincronización automática con iCloud.

struct BackupFile: Codable {
    var version = 1
    var exportedAt = Date()
    var episodes: [EpisodeDTO]
    var dayLogs: [DayLogDTO]
    var midas: [MidasDTO]
    var medications: [MedicationDTO]
}

struct EpisodeDTO: Codable {
    var uuid: UUID
    var start: Date
    var end: Date?
    var intensity: Int
    var zones: [String]
    var symptoms: [String]
    var triggers: [String]
    var relief: [String]
    var meds: [MedDose]
    var note: String
}

struct DayLogDTO: Codable {
    var uuid: UUID
    var date: Date
    var meds: [MedDose]
    var note: String
}

struct MidasDTO: Codable {
    var uuid: UUID
    var date: Date
    var answers: [Int]
    var headacheDays: Int
    var painLevel: Int
}

struct MedicationDTO: Codable {
    var name: String
    var dose: String
}

enum Backup {
    static func make(context: ModelContext) throws -> Data {
        let episodes = try context.fetch(FetchDescriptor<Episode>())
        let logs = try context.fetch(FetchDescriptor<DayLog>())
        let midas = try context.fetch(FetchDescriptor<MidasResult>())
        let meds = try context.fetch(FetchDescriptor<SavedMedication>())
        let file = BackupFile(
            episodes: episodes.map {
                EpisodeDTO(uuid: $0.uuid, start: $0.start, end: $0.end, intensity: $0.intensity,
                           zones: $0.zones, symptoms: $0.symptoms, triggers: $0.triggers,
                           relief: $0.relief, meds: $0.meds, note: $0.note)
            },
            dayLogs: logs.map { DayLogDTO(uuid: $0.uuid, date: $0.date, meds: $0.meds, note: $0.note) },
            midas: midas.map {
                MidasDTO(uuid: $0.uuid, date: $0.date, answers: $0.answers,
                         headacheDays: $0.headacheDays, painLevel: $0.painLevel)
            },
            medications: meds.map { MedicationDTO(name: $0.name, dose: $0.dose) })
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(file)
    }

    /// Añade lo que no existe todavía. Devuelve cuántas migrañas se importaron.
    static func restore(_ data: Data, into context: ModelContext) throws -> Int {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let file = try decoder.decode(BackupFile.self, from: data)

        let existingEpisodes = Set(try context.fetch(FetchDescriptor<Episode>()).map(\.uuid))
        let existingLogs = Set(try context.fetch(FetchDescriptor<DayLog>()).map(\.uuid))
        let existingMidas = Set(try context.fetch(FetchDescriptor<MidasResult>()).map(\.uuid))
        let existingMeds = Set(try context.fetch(FetchDescriptor<SavedMedication>()).map(\.displayName))

        var imported = 0
        for dto in file.episodes where !existingEpisodes.contains(dto.uuid) {
            let e = Episode(start: dto.start)
            e.uuid = dto.uuid
            e.end = dto.end
            e.intensity = dto.intensity
            e.zones = dto.zones
            e.symptoms = dto.symptoms
            e.triggers = dto.triggers
            e.relief = dto.relief
            e.meds = dto.meds
            e.note = dto.note
            context.insert(e)
            imported += 1
        }
        for dto in file.dayLogs where !existingLogs.contains(dto.uuid) {
            let l = DayLog(date: dto.date)
            l.uuid = dto.uuid
            l.meds = dto.meds
            l.note = dto.note
            context.insert(l)
        }
        for dto in file.midas where !existingMidas.contains(dto.uuid) {
            let m = MidasResult(answers: dto.answers, headacheDays: dto.headacheDays, painLevel: dto.painLevel)
            m.uuid = dto.uuid
            m.date = dto.date
            context.insert(m)
        }
        for dto in file.medications {
            let s = SavedMedication(name: dto.name, dose: dto.dose)
            if !existingMeds.contains(s.displayName) { context.insert(s) }
        }
        try context.save()
        return imported
    }

    @MainActor
    static func deleteEverything(context: ModelContext) {
        for e in (try? context.fetch(FetchDescriptor<Episode>())) ?? [] { EpisodeActions.delete(e, context: context) }
        for l in (try? context.fetch(FetchDescriptor<DayLog>())) ?? [] { context.delete(l) }
        for m in (try? context.fetch(FetchDescriptor<MidasResult>())) ?? [] { context.delete(m) }
        for s in (try? context.fetch(FetchDescriptor<SavedMedication>())) ?? [] { context.delete(s) }
        try? context.save()
    }
}

struct JSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

enum PDFExporter {
    /// Dibuja una vista SwiftUI en un PDF tamaño A4, en varias páginas si hace falta.
    @MainActor
    static func render<V: View>(_ view: V, fileName: String) -> URL? {
        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = ProposedViewSize(width: 595, height: nil)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(fileName).pdf")
        var ok = false
        renderer.render { size, draw in
            let pageHeight: CGFloat = 842
            var box = CGRect(x: 0, y: 0, width: size.width, height: pageHeight)
            guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            let pages = max(1, Int(ceil(size.height / pageHeight)))
            for page in 0..<pages {
                ctx.beginPDFPage(nil)
                ctx.saveGState()
                ctx.translateBy(x: 0, y: -(size.height - pageHeight * CGFloat(page + 1)))
                draw(ctx)
                ctx.restoreGState()
                ctx.endPDFPage()
            }
            ctx.closePDF()
            ok = true
        }
        return ok ? url : nil
    }
}
