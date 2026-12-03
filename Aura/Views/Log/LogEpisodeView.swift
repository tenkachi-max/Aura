import SwiftUI
import SwiftData

enum LogStep: Int, CaseIterable, Identifiable {
    case time, intensity, location, symptoms, triggers, meds, relief, notes
    var id: Int { rawValue }

    var short: String {
        switch self {
        case .time: return "Durac."
        case .intensity: return "Intens."
        case .location: return "Local."
        case .symptoms: return "Síntomas"
        case .triggers: return "Desenc."
        case .meds: return "Medic."
        case .relief: return "Alivio"
        case .notes: return "Notas"
        }
    }

    var icon: String {
        switch self {
        case .time: return "clock"
        case .intensity: return "chart.bar"
        case .location: return "brain.head.profile"
        case .symptoms: return "waveform.path.ecg"
        case .triggers: return "scope"
        case .meds: return "pills"
        case .relief: return "leaf"
        case .notes: return "square.and.pencil"
        }
    }

    var question: String {
        switch self {
        case .time: return "¿Cuándo empezó?"
        case .intensity: return "¿Qué tan fuerte es el dolor?"
        case .location: return "¿Dónde te duele?"
        case .symptoms: return "¿Qué síntomas tienes?"
        case .triggers: return "¿Qué pudo desencadenarla?"
        case .meds: return "¿Tomaste algo?"
        case .relief: return "¿Qué te ayudó?"
        case .notes: return "Notas"
        }
    }

    var next: LogStep? { LogStep(rawValue: rawValue + 1) }
}

struct EpisodeDraft {
    var start: Date
    var ongoing: Bool
    var end: Date
    var intensity: Int
    var zones: [String]
    var symptoms: [String]
    var triggers: [String]
    var relief: [String]
    var meds: [MedDose]
    var note: String

    init(episode: Episode?, defaultStart: Date) {
        if let e = episode {
            start = e.start
            ongoing = e.isOngoing
            end = e.end ?? max(Date(), e.start)
            intensity = e.intensity
            zones = e.zones
            symptoms = e.symptoms
            triggers = e.triggers
            relief = e.relief
            meds = e.meds
            note = e.note
        } else {
            let now = Date()
            let isPast = defaultStart < now.addingTimeInterval(-30 * 60)
            start = min(defaultStart, now)
            ongoing = !isPast
            end = isPast ? min(defaultStart.addingTimeInterval(4 * 3600), now) : now
            intensity = 5
            zones = []
            symptoms = []
            triggers = []
            relief = []
            meds = []
            note = ""
        }
    }

    func apply(to e: Episode) {
        e.start = start
        e.end = ongoing ? nil : max(end, start)
        e.intensity = intensity
        e.zones = zones
        e.symptoms = symptoms
        e.triggers = triggers
        e.relief = relief
        e.meds = meds
        e.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func isFilled(_ step: LogStep) -> Bool {
        switch step {
        case .time, .intensity: return true
        case .location: return !zones.isEmpty
        case .symptoms: return !symptoms.isEmpty
        case .triggers: return !triggers.isEmpty
        case .meds: return !meds.isEmpty
        case .relief: return !relief.isEmpty
        case .notes: return !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
}

struct LogEpisodeView: View {
    let episode: Episode?
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage("painScale") private var painScale = 10
    @State private var draft: EpisodeDraft
    @State private var step: LogStep = .time
    @State private var face: HeadFace = .front
    @State private var confirmDelete = false

    init(episode: Episode?, defaultStart: Date = Date()) {
        self.episode = episode
        _draft = State(initialValue: EpisodeDraft(episode: episode, defaultStart: defaultStart))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ProgressView(value: Double(step.rawValue + 1), total: Double(LogStep.allCases.count))
                    .tint(Theme.rose)
                    .padding(.horizontal, 20)
                    .padding(.top, 4)

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text(step.question)
                            .font(.largeTitle.bold())
                            .fixedSize(horizontal: false, vertical: true)
                        stepContent
                    }
                    .padding(20)
                }
                .id(step)
                .scrollDismissesKeyboard(.interactively)

                stepBar

                Button(step.next == nil ? "Guardar" : "Siguiente") {
                    if let next = step.next {
                        withAnimation(.snappy) { step = next }
                    } else {
                        save()
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            }
            .background(Theme.background)
            .navigationTitle(episode == nil ? "Registrar migraña" : "Editar migraña")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Cerrar")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { save() }.bold()
                }
            }
            .confirmationDialog("¿Eliminar esta migraña?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Eliminar", role: .destructive) { delete() }
            }
        }
    }

    // MARK: Barra de pasos

    private var stepBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(LogStep.allCases) { s in
                        Button {
                            withAnimation(.snappy) { step = s }
                        } label: {
                            VStack(spacing: 4) {
                                ZStack(alignment: .topTrailing) {
                                    Image(systemName: s.icon).font(.system(size: 18))
                                    if draft.isFilled(s) && s != step {
                                        Circle().fill(Theme.rose).frame(width: 6, height: 6).offset(x: 6, y: -2)
                                    }
                                }
                                Text(s.short).font(.caption2.weight(.medium))
                            }
                            .frame(width: 66, height: 54)
                            .foregroundStyle(s == step ? Theme.rose : Color.secondary)
                            .background(s == step ? Theme.rose.opacity(0.12) : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .id(s)
                    }
                }
                .padding(.horizontal, 12)
            }
            .padding(.vertical, 8)
            .onChange(of: step) { _, newValue in
                withAnimation { proxy.scrollTo(newValue, anchor: .center) }
            }
        }
    }

    // MARK: Contenido de cada paso

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .time:
            TimeStep(draft: $draft)
        case .intensity:
            IntensityPicker(value: $draft.intensity, scale: painScale)
        case .location:
            locationStep
        case .symptoms:
            OptionGrid(options: Catalog.symptoms, selection: $draft.symptoms, customKey: "customSymptoms")
        case .triggers:
            OptionGrid(options: Catalog.triggers, selection: $draft.triggers, customKey: "customTriggers")
        case .meds:
            MedsEditor(meds: $draft.meds)
        case .relief:
            OptionGrid(options: Catalog.relief, selection: $draft.relief, customKey: "customRelief")
        case .notes:
            notesStep
        }
    }

    private var locationStep: some View {
        VStack(spacing: 16) {
            Picker("Vista", selection: $face) {
                ForEach(HeadFace.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)

            VStack(spacing: 8) {
                HStack {
                    Text(face == .front ? "DERECHO" : "IZQUIERDO")
                    Spacer()
                    Text(face == .front ? "IZQUIERDO" : "DERECHO")
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

                HeadMapView(face: face, selected: Set(draft.zones)) { id in
                    withAnimation(.easeOut(duration: 0.15)) {
                        if let i = draft.zones.firstIndex(of: id) { draft.zones.remove(at: i) } else { draft.zones.append(id) }
                    }
                }
                .frame(maxHeight: 380)
            }
            .card()

            if draft.zones.isEmpty {
                Text("Toca las zonas donde sientes el dolor. Cambia a «Detrás» para la nuca.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    if let side = HeadZone.side(for: draft.zones) {
                        Text("Lado: \(side.label)").font(.headline)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], alignment: .leading, spacing: 8) {
                        ForEach(draft.zones, id: \.self) { id in
                            Button {
                                draft.zones.removeAll { $0 == id }
                            } label: {
                                HStack(spacing: 6) {
                                    Text(HeadZone.zone(id)?.name ?? id).font(.footnote.weight(.medium)).lineLimit(1)
                                    Image(systemName: "xmark").font(.caption2.weight(.bold))
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .foregroundStyle(Theme.rose)
                                .background(Theme.rose.opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .card()
            }
        }
    }

    private var notesStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            ZStack(alignment: .topLeading) {
                if draft.note.isEmpty {
                    Text("¿Algo más que quieras recordar? Comidas, sueño, lo que funcionó…")
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 17)
                        .padding(.vertical, 20)
                }
                TextEditor(text: $draft.note)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 220)
                    .padding(12)
            }
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

            if episode != nil {
                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Label("Eliminar migraña", systemImage: "trash")
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    // MARK: Acciones

    private func save() {
        let target = episode ?? Episode(start: draft.start)
        draft.apply(to: target)
        if episode == nil { context.insert(target) }
        try? context.save()
        Task { await HealthKitManager.shared.sync(target) }
        dismiss()
    }

    private func delete() {
        guard let episode else { return }
        EpisodeActions.delete(episode, context: context)
        dismiss()
    }
}

// MARK: - Paso: duración

struct TimeStep: View {
    @Binding var draft: EpisodeDraft

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 14) {
                DatePicker("Inicio", selection: $draft.start, in: ...Date())
                    .font(.headline)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        chip("Ahora") { draft.start = Date() }
                        chip("Hace 1 h") { draft.start = Date().addingTimeInterval(-3600) }
                        chip("Hace 3 h") { draft.start = Date().addingTimeInterval(-3 * 3600) }
                        chip("Al despertar") {
                            let wake = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date()
                            draft.start = min(wake, Date())
                        }
                    }
                }
            }
            .card()

            VStack(alignment: .leading, spacing: 14) {
                Toggle("Todavía me duele", isOn: $draft.ongoing.animation())
                    .font(.headline)
                    .tint(Theme.rose)
                if !draft.ongoing {
                    DatePicker("Fin", selection: $draft.end, in: draft.start...max(Date(), draft.start))
                        .font(.headline)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach([1, 2, 4, 8, 12, 24], id: \.self) { h in
                                chip("\(h) h") {
                                    draft.end = min(draft.start.addingTimeInterval(Double(h) * 3600), max(Date(), draft.start))
                                }
                            }
                        }
                    }
                    Text("Duración: \(Fmt.duration(max(0, draft.end.timeIntervalSince(draft.start))))")
                        .foregroundStyle(.secondary)
                } else {
                    Text("Cuando termine, ábrela desde Resumen y toca «Terminó ahora».")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .card()
        }
        .onChange(of: draft.start) { _, newStart in
            if draft.end < newStart { draft.end = newStart }
        }
        .onChange(of: draft.ongoing) { _, ongoing in
            if !ongoing && (draft.end < draft.start || draft.end > Date()) {
                draft.end = max(draft.start, min(draft.start.addingTimeInterval(3600), Date()))
            }
        }
    }

    private func chip(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Theme.fill, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Paso: intensidad

struct IntensityPicker: View {
    @Binding var value: Int
    let scale: Int

    var body: some View {
        if scale == 3 {
            VStack(spacing: 12) {
                ForEach(Severity.allCases) { s in
                    let isOn = Severity(intensity: value) == s
                    Button {
                        value = s.representativeIntensity
                    } label: {
                        HStack(spacing: 14) {
                            Circle().fill(s.color).frame(width: 30, height: 30)
                            Text(s == .severe ? "Intensa" : s.label).font(.title3.weight(.semibold))
                            Spacer()
                            if isOn { Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(Theme.rose) }
                        }
                        .card()
                        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .stroke(isOn ? Theme.rose : Color.clear, lineWidth: 2))
                    }
                    .buttonStyle(.plain)
                }
            }
        } else {
            VStack(spacing: 22) {
                VStack(spacing: 2) {
                    Text("\(value)")
                        .font(.system(size: 88, weight: .bold, design: .rounded))
                        .foregroundStyle(Severity(intensity: value).color)
                        .contentTransition(.numericText())
                    Text(Severity(intensity: value).label)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)

                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(1...10, id: \.self) { i in
                        Button {
                            withAnimation(.snappy) { value = i }
                        } label: {
                            VStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(i <= value ? Severity(intensity: i).color : Theme.fill)
                                    .frame(height: 22 + CGFloat(i) * 9)
                                Text("\(i)")
                                    .font(.caption.weight(i == value ? .bold : .regular))
                                    .foregroundStyle(i == value ? Color.primary : Color.secondary)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Intensidad \(i)")
                    }
                }
                .frame(height: 140, alignment: .bottom)

                Slider(value: Binding(get: { Double(value) }, set: { value = Int($0.rounded()) }),
                       in: 1...10, step: 1)
                    .tint(Severity(intensity: value).color)
            }
            .card(padding: 20)
        }
    }
}
