import Foundation
import HealthKit
import SwiftData

/// Guarda cada migraña como «Dolor de cabeza» en Apple Salud.
@MainActor
final class HealthKitManager {
    static let shared = HealthKitManager()

    private let store = HKHealthStore()
    private let headache = HKCategoryType(.headache)

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }
    var isEnabled: Bool { UserDefaults.standard.bool(forKey: "healthEnabled") }

    func requestAccess() async -> Bool {
        guard isAvailable else { return false }
        return await withCheckedContinuation { cont in
            store.requestAuthorization(toShare: [headache], read: [headache]) { ok, _ in
                cont.resume(returning: ok)
            }
        }
    }

    private func healthValue(for intensity: Int) -> Int {
        switch Severity(intensity: intensity) {
        case .mild: return HKCategoryValueSeverity.mild.rawValue
        case .moderate: return HKCategoryValueSeverity.moderate.rawValue
        case .severe: return HKCategoryValueSeverity.severe.rawValue
        }
    }

    static func intensity(fromHealthValue value: Int) -> Int {
        switch value {
        case HKCategoryValueSeverity.mild.rawValue: return 2
        case HKCategoryValueSeverity.severe.rawValue: return 8
        default: return 5
        }
    }

    /// Crea o reemplaza la muestra en Salud. Las migrañas en curso se guardan al terminar.
    func sync(_ episode: Episode) async {
        guard isEnabled, isAvailable else { return }
        if let old = episode.healthSampleID {
            await deleteSample(id: old)
            episode.healthSampleID = nil
        }
        guard let end = episode.end else {
            try? episode.modelContext?.save()
            return
        }
        let sample = HKCategorySample(
            type: headache,
            value: healthValue(for: episode.intensity),
            start: episode.start,
            end: max(end, episode.start.addingTimeInterval(60)),
            metadata: [HKMetadataKeyExternalUUID: episode.uuid.uuidString])
        let ok: Bool = await withCheckedContinuation { cont in
            store.save(sample) { ok, _ in cont.resume(returning: ok) }
        }
        if ok { episode.healthSampleID = sample.uuid.uuidString }
        try? episode.modelContext?.save()
    }

    func deleteSample(id: String) async {
        guard isAvailable, let uuid = UUID(uuidString: id) else { return }
        let predicate = HKQuery.predicateForObject(with: uuid)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            store.deleteObjects(of: headache, predicate: predicate) { _, _, _ in cont.resume() }
        }
    }

    /// Dolores de cabeza registrados por otras apps (o a mano en Salud).
    func externalHeadaches(since: Date) async -> [HKCategorySample] {
        guard isAvailable else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: since, end: Date())
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
        let samples: [HKCategorySample] = await withCheckedContinuation { cont in
            let query = HKSampleQuery(sampleType: headache, predicate: predicate,
                                      limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, results, _ in
                cont.resume(returning: (results as? [HKCategorySample]) ?? [])
            }
            store.execute(query)
        }
        let myBundle = Bundle.main.bundleIdentifier
        return samples.filter {
            $0.sourceRevision.source.bundleIdentifier != myBundle
                && $0.value != HKCategoryValueSeverity.notPresent.rawValue
        }
    }
}

enum EpisodeActions {
    @MainActor
    static func finish(_ episode: Episode, context: ModelContext) {
        episode.end = Date()
        try? context.save()
        Task { await HealthKitManager.shared.sync(episode) }
    }

    @MainActor
    static func delete(_ episode: Episode, context: ModelContext) {
        if let id = episode.healthSampleID, HealthKitManager.shared.isEnabled {
            Task { await HealthKitManager.shared.deleteSample(id: id) }
        }
        context.delete(episode)
        try? context.save()
    }
}
