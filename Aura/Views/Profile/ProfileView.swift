import SwiftUI
import SwiftData

struct ProfileView: View {
    @Environment(\.modelContext) private var context
    @AppStorage("painScale") private var painScale = 10
    @AppStorage("sex") private var sex = ""
    @AppStorage("birthYear") private var birthYear = 0
    @AppStorage("appearance") private var appearance = 0
    @AppStorage("healthEnabled") private var healthEnabled = false
    @AppStorage("hasPressureLocation") private var hasLocation = false
    @AppStorage("pressureCity") private var city = ""
    @Query private var episodes: [Episode]
    @Query(sort: \MidasResult.date, order: .reverse) private var midas: [MidasResult]

    @State private var exportDoc: JSONDocument?
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var showDeleteAll = false
    @State private var showLocation = false
    @State private var alertMessage: String?
    @State private var importingHealth = false

    private var iCloudAvailable: Bool { FileManager.default.ubiquityIdentityToken != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 16) {
                        AuraMark(size: 64)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Aura").font(.title2.bold())
                            Text("\(episodes.count) \(episodes.count == 1 ? "migraña registrada" : "migrañas registradas")")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section("Sobre ti") {
                    Picker("Sexo", selection: $sex) {
                        Text("Sin indicar").tag("")
                        ForEach(Catalog.sexes, id: \.self) { Text($0).tag($0) }
                    }
                    Picker("Año de nacimiento", selection: $birthYear) {
                        Text("Sin indicar").tag(0)
                        ForEach((1930...Calendar.current.component(.year, from: Date())).reversed(), id: \.self) {
                            Text(String($0)).tag($0)
                        }
                    }
                }

                Section {
                    Picker("Escala de dolor", selection: $painScale) {
                        Text("10 puntos").tag(10)
                        Text("3 niveles").tag(3)
                    }
                    Picker("Apariencia", selection: $appearance) {
                        Text("Sistema").tag(0)
                        Text("Clara").tag(1)
                        Text("Oscura").tag(2)
                    }
                    NavigationLink { MedicationsView() } label: {
                        Label("Mis medicamentos", systemImage: "pills.fill")
                    }
                    NavigationLink { MidasView() } label: {
                        HStack {
                            Label("Cuestionario MIDAS", systemImage: "list.clipboard")
                            Spacer()
                            if let last = midas.first {
                                Text("Grado \(MidasGrade(score: last.score).roman)").foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("Preferencias")
                }

                Section {
                    Toggle(isOn: Binding(get: { healthEnabled }, set: { setHealth($0) })) {
                        Label("Guardar en Apple Salud", systemImage: "heart.fill")
                    }
                    if healthEnabled {
                        Button {
                            importFromHealth()
                        } label: {
                            HStack {
                                Label("Importar dolores de cabeza de Salud", systemImage: "square.and.arrow.down")
                                if importingHealth { Spacer(); ProgressView() }
                            }
                        }
                        .disabled(importingHealth)
                    }
                    Button {
                        showLocation = true
                    } label: {
                        HStack {
                            Label("Ubicación para la presión", systemImage: "location")
                            Spacer()
                            Text(hasLocation ? city : "Sin configurar").foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(.primary)
                } header: {
                    Text("Conexiones")
                } footer: {
                    Text("Cada migraña terminada se guarda como «Dolor de cabeza» en Salud, con su gravedad.")
                }

                Section {
                    HStack {
                        Label("iCloud", systemImage: "icloud.fill")
                        Spacer()
                        Text(iCloudAvailable ? "Sincronizando" : "No disponible")
                            .foregroundStyle(iCloudAvailable ? Color.green : Color.secondary)
                    }
                    Button {
                        exportBackup()
                    } label: {
                        Label("Exportar copia (JSON)", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        showImporter = true
                    } label: {
                        Label("Importar copia", systemImage: "square.and.arrow.down")
                    }
                    Button(role: .destructive) {
                        showDeleteAll = true
                    } label: {
                        Label("Borrar todos los datos", systemImage: "trash")
                    }
                } header: {
                    Text("Tus datos")
                } footer: {
                    Text(iCloudAvailable
                         ? "Tus registros se guardan en tu iCloud privado y se sincronizan entre tus dispositivos. Nadie más tiene acceso."
                         : "Inicia sesión en iCloud en Ajustes para sincronizar entre dispositivos. Mientras tanto, los datos quedan solo en este iPhone.")
                }

                Section {
                    Text("Aura es una herramienta de registro personal. No hace diagnósticos ni reemplaza la opinión de un profesional de la salud. Ante un dolor de cabeza repentino e intenso, distinto a lo habitual o con síntomas neurológicos, busca atención médica urgente.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Link("Datos de presión: Open-Meteo.com", destination: URL(string: "https://open-meteo.com/")!)
                        .font(.footnote)
                } header: {
                    Text("Acerca de")
                } footer: {
                    Text("Versión \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"))")
                }
            }
            .navigationTitle("Perfil")
            .fileExporter(isPresented: $showExporter, document: exportDoc, contentType: .json,
                          defaultFilename: "Aura copia \(Fmt.dayYear(Date()))") { result in
                if case .failure = result { alertMessage = "No se pudo guardar la copia." }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
                importBackup(result)
            }
            .confirmationDialog("¿Borrar todos los datos?", isPresented: $showDeleteAll, titleVisibility: .visible) {
                Button("Borrar todo", role: .destructive) { Backup.deleteEverything(context: context) }
            } message: {
                Text("Se borrarán todas las migrañas, registros y resultados en este iPhone y en iCloud. No se puede deshacer.")
            }
            .sheet(isPresented: $showLocation) {
                NavigationStack {
                    Form {
                        Section { LocationPicker { showLocation = false } }
                    }
                    .navigationTitle("Ubicación")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("Cerrar") { showLocation = false } }
                    }
                }
                .presentationDetents([.medium])
            }
            .alert("Aura", isPresented: Binding(get: { alertMessage != nil }, set: { if !$0 { alertMessage = nil } })) {
                Button("OK") { alertMessage = nil }
            } message: {
                Text(alertMessage ?? "")
            }
        }
    }

    // MARK: Acciones

    private func setHealth(_ on: Bool) {
        guard on else {
            healthEnabled = false
            return
        }
        Task { @MainActor in
            let ok = await HealthKitManager.shared.requestAccess()
            healthEnabled = ok
            if !ok {
                alertMessage = "Apple Salud no está disponible en este dispositivo."
                return
            }
            // Sube las migrañas ya terminadas que aún no están en Salud.
            for e in episodes where e.end != nil && e.healthSampleID == nil {
                await HealthKitManager.shared.sync(e)
            }
        }
    }

    private func importFromHealth() {
        importingHealth = true
        Task { @MainActor in
            defer { importingHealth = false }
            let samples = await HealthKitManager.shared.externalHeadaches(since: Date().adding(days: -365 * 3))
            var added = 0
            for s in samples {
                let exists = episodes.contains { abs($0.start.timeIntervalSince(s.startDate)) < 30 * 60 }
                if exists { continue }
                let e = Episode(start: s.startDate)
                e.end = s.endDate
                e.intensity = HealthKitManager.intensity(fromHealthValue: s.value)
                e.note = "Importado de Apple Salud"
                context.insert(e)
                added += 1
            }
            try? context.save()
            alertMessage = added == 0 ? "No hay dolores de cabeza nuevos en Salud."
                : "Se importaron \(added) \(added == 1 ? "registro" : "registros") de Salud."
        }
    }

    private func exportBackup() {
        do {
            exportDoc = JSONDocument(data: try Backup.make(context: context))
            showExporter = true
        } catch {
            alertMessage = "No se pudo crear la copia."
        }
    }

    private func importBackup(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let n = try Backup.restore(data, into: context)
            alertMessage = "Copia importada: \(n) \(n == 1 ? "migraña nueva" : "migrañas nuevas")."
        } catch {
            alertMessage = "El archivo no es una copia válida de Aura."
        }
    }
}

// MARK: - Medicamentos guardados

struct MedicationsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \SavedMedication.name) private var meds: [SavedMedication]
    @State private var showNew = false
    @State private var name = ""
    @State private var dose = ""

    var body: some View {
        List {
            if meds.isEmpty {
                Text("Guarda aquí los medicamentos que tomas para elegirlos rápido al registrar.")
                    .foregroundStyle(.secondary)
            }
            ForEach(meds) { m in
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.name).font(.headline)
                    if !m.dose.isEmpty { Text(m.dose).foregroundStyle(.secondary) }
                }
            }
            .onDelete { offsets in
                for i in offsets { context.delete(meds[i]) }
                try? context.save()
            }
        }
        .navigationTitle("Mis medicamentos")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showNew = true } label: { Image(systemName: "plus") }
            }
        }
        .alert("Nuevo medicamento", isPresented: $showNew) {
            TextField("Nombre", text: $name)
            TextField("Dosis (opcional)", text: $dose)
            Button("Cancelar", role: .cancel) { name = ""; dose = "" }
            Button("Guardar") {
                let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if !n.isEmpty {
                    context.insert(SavedMedication(name: n, dose: dose.trimmingCharacters(in: .whitespacesAndNewlines)))
                    try? context.save()
                }
                name = ""
                dose = ""
            }
        }
    }
}
