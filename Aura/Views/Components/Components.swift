import SwiftUI
import SwiftData

// MARK: - Cuadrícula de opciones (síntomas, desencadenantes, alivio)

struct OptionGrid: View {
    let options: [Option]
    @Binding var selection: [String]
    @AppStorage private var customRaw: String
    @State private var showAdd = false
    @State private var newName = ""

    init(options: [Option], selection: Binding<[String]>, customKey: String) {
        self.options = options
        self._selection = selection
        self._customRaw = AppStorage(wrappedValue: "", customKey)
    }

    private var allOptions: [Option] {
        var list = options
        var seen = Set(list.map(\.name))
        for name in ListCoding.decode(customRaw) + selection where !seen.contains(name) {
            list.append(Option(name: name, icon: "tag"))
            seen.insert(name)
        }
        return list
    }

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
            ForEach(allOptions) { option in
                let isOn = selection.contains(option.name)
                Button {
                    toggle(option.name)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: option.icon)
                            .font(.system(size: 17))
                            .frame(width: 22)
                        Text(option.name)
                            .font(.subheadline.weight(.medium))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 56)
                    .foregroundStyle(isOn ? Color.white : Color.primary)
                    .background(isOn ? AnyShapeStyle(Theme.roseGradient) : AnyShapeStyle(Theme.card),
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
            Button {
                showAdd = true
            } label: {
                Label("Añadir otro", systemImage: "plus")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .foregroundStyle(Theme.rose)
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Theme.rose.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
            }
            .buttonStyle(.plain)
        }
        .alert("Añadir opción", isPresented: $showAdd) {
            TextField("Nombre", text: $newName)
            Button("Cancelar", role: .cancel) { newName = "" }
            Button("Añadir") { addCustom() }
        }
    }

    private func toggle(_ name: String) {
        if let i = selection.firstIndex(of: name) { selection.remove(at: i) } else { selection.append(name) }
    }

    private func addCustom() {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        newName = ""
        guard !name.isEmpty else { return }
        var custom = ListCoding.decode(customRaw)
        if !custom.contains(name) && !options.contains(where: { $0.name == name }) {
            custom.append(name)
            customRaw = ListCoding.encode(custom)
        }
        if !selection.contains(name) { selection.append(name) }
    }
}

// MARK: - Editor de medicamentos

struct MedsEditor: View {
    @Binding var meds: [MedDose]
    var showEffect: Bool = true
    @Environment(\.modelContext) private var context
    @Query(sort: \SavedMedication.name) private var saved: [SavedMedication]
    @State private var showNew = false
    @State private var newName = ""
    @State private var newDose = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(meds) { med in
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: "pills.fill").foregroundStyle(Theme.violet)
                        Text(med.displayName).font(.headline)
                        Spacer()
                        Button {
                            meds.removeAll { $0.id == med.id }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Quitar \(med.displayName)")
                    }
                    if showEffect {
                        Picker("Efecto", selection: effectBinding(med.id)) {
                            ForEach(MedEffect.rated) { Text($0.label).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                }
                .card(padding: 16)
            }

            Menu {
                ForEach(saved) { s in
                    Button(s.displayName) { meds.append(MedDose(name: s.name, dose: s.dose)) }
                }
                if saved.isEmpty {
                    ForEach(Catalog.commonMeds.indices, id: \.self) { i in
                        let m = Catalog.commonMeds[i]
                        Button("\(m.name) \(m.dose)") {
                            meds.append(MedDose(name: m.name, dose: m.dose))
                            remember(name: m.name, dose: m.dose)
                        }
                    }
                }
                Divider()
                Button { showNew = true } label: { Label("Nuevo medicamento…", systemImage: "plus") }
            } label: {
                Label("Añadir medicamento", systemImage: "plus.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .foregroundStyle(Theme.violet)
                    .background(Theme.violet.opacity(0.12), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
        .alert("Nuevo medicamento", isPresented: $showNew) {
            TextField("Nombre (ej. Ibuprofeno)", text: $newName)
            TextField("Dosis (ej. 400 mg)", text: $newDose)
            Button("Cancelar", role: .cancel) { newName = ""; newDose = "" }
            Button("Añadir") { addNew() }
        }
    }

    private func effectBinding(_ id: UUID) -> Binding<MedEffect> {
        Binding(
            get: { meds.first { $0.id == id }?.effect ?? .unknown },
            set: { value in
                if let i = meds.firstIndex(where: { $0.id == id }) { meds[i].effect = value }
            })
    }

    private func addNew() {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        let dose = newDose.trimmingCharacters(in: .whitespacesAndNewlines)
        newName = ""; newDose = ""
        guard !name.isEmpty else { return }
        meds.append(MedDose(name: name, dose: dose))
        remember(name: name, dose: dose)
    }

    private func remember(name: String, dose: String) {
        guard !saved.contains(where: { $0.name == name && $0.dose == dose }) else { return }
        context.insert(SavedMedication(name: name, dose: dose))
        try? context.save()
    }
}

// MARK: - Fila de migraña

struct EpisodeRow: View {
    let episode: Episode

    var body: some View {
        HStack(spacing: 14) {
            Text("\(episode.intensity)")
                .font(.headline.monospacedDigit())
                .foregroundStyle(episode.severity.textColor)
                .frame(width: 44, height: 44)
                .background(episode.severity.color, in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text("\(Fmt.capitalized(Fmt.dayLong(episode.start))) · \(Fmt.time(episode.start))")
                    .font(.headline)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }

    private var subtitle: String {
        var parts = [episode.isOngoing ? "En curso" : Fmt.duration(episode.duration), episode.severity.label]
        if let side = episode.side { parts.append(side.label) }
        if !episode.meds.isEmpty { parts.append(episode.meds.map(\.displayName).joined(separator: ", ")) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Barras horizontales

struct BarList: View {
    let items: [CountItem]
    var total: Int? = nil
    var color: Color = Theme.rose
    var limit: Int = 8

    var body: some View {
        let maxCount = max(1, items.map(\.count).max() ?? 1)
        VStack(alignment: .leading, spacing: 10) {
            ForEach(items.prefix(limit)) { item in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(item.name).font(.subheadline)
                        Spacer()
                        Text(total.map { "\(percent(item.count, $0))%" } ?? "\(item.count)")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                    }
                    GeometryReader { g in
                        Capsule()
                            .fill(color)
                            .frame(width: max(6, g.size.width * CGFloat(item.count) / CGFloat(maxCount)))
                    }
                    .frame(height: 8)
                }
            }
        }
    }
}

struct StatTile: View {
    let value: String
    let label: String
    let icon: String
    var tint: Color = Theme.rose

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value).font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit()
                Image(systemName: icon).foregroundStyle(tint)
            }
            Text(label).font(.footnote).foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.background, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

// MARK: - Registro del día (medicación sin migraña)

struct DayLogSheet: View {
    let date: Date
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var logs: [DayLog]
    @State private var meds: [MedDose] = []
    @State private var note = ""
    @State private var loaded = false

    init(date: Date) {
        let start = date.startOfDay
        let end = start.adding(days: 1)
        self.date = start
        _logs = Query(filter: #Predicate<DayLog> { $0.date >= start && $0.date < end })
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Anota la medicación que tomaste aunque no tuvieras migraña: cuenta para los días con medicación.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("Medicamentos").font(.headline)
                    MedsEditor(meds: $meds, showEffect: false)
                    Text("Notas").font(.headline)
                    TextField("¿Cómo te sentiste hoy?", text: $note, axis: .vertical)
                        .lineLimit(3...8)
                        .card(padding: 16)
                }
                .padding(20)
            }
            .background(Theme.background)
            .navigationTitle(Fmt.capitalized(Fmt.dayLong(date)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Guardar") { save() }.bold() }
            }
            .onAppear {
                guard !loaded else { return }
                meds = logs.first?.meds ?? []
                note = logs.first?.note ?? ""
                loaded = true
            }
        }
    }

    private func save() {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let log = logs.first {
            if meds.isEmpty && trimmed.isEmpty {
                context.delete(log)
            } else {
                log.meds = meds
                log.note = trimmed
            }
        } else if !(meds.isEmpty && trimmed.isEmpty) {
            let log = DayLog(date: date)
            log.meds = meds
            log.note = trimmed
            context.insert(log)
        }
        try? context.save()
        dismiss()
    }
}
