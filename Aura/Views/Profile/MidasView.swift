import SwiftUI
import SwiftData

/// Cuestionario MIDAS (Migraine Disability Assessment), últimos 3 meses.
struct MidasView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \MidasResult.date, order: .reverse) private var results: [MidasResult]
    @State private var answers = Array(repeating: 0, count: 5)
    @State private var headacheDays = 0
    @State private var painLevel = 5
    @State private var showForm = false

    static let questions = [
        "¿Cuántos días faltaste al trabajo o a clases por tus dolores de cabeza?",
        "¿Cuántos días tu rendimiento en el trabajo o estudios se redujo a la mitad o menos? (sin contar los días que faltaste)",
        "¿Cuántos días no hiciste tareas domésticas por tus dolores de cabeza?",
        "¿Cuántos días tu rendimiento en las tareas domésticas se redujo a la mitad o menos? (sin contar los anteriores)",
        "¿Cuántos días te perdiste actividades familiares, sociales o de ocio?",
    ]

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Mide cuánto afectan las migrañas a tu vida en los últimos 3 meses. Comparte el resultado con tu médico.")
                    Button(results.isEmpty ? "Responder el cuestionario" : "Responder de nuevo") { startForm() }
                        .buttonStyle(PrimaryButtonStyle(gradient: Theme.violetGradient))
                        .padding(.top, 6)
                }
                .padding(.vertical, 6)
            }

            if let last = results.first {
                Section("Último resultado") {
                    resultView(last)
                }
            }

            if results.count > 1 {
                Section("Historial") {
                    ForEach(results.dropFirst()) { r in
                        let g = MidasGrade(score: r.score)
                        HStack {
                            Text(Fmt.dayYear(r.date))
                            Spacer()
                            Text("\(r.score) puntos · grado \(g.roman)").foregroundStyle(.secondary)
                        }
                    }
                    .onDelete { offsets in
                        let list = Array(results.dropFirst())
                        for i in offsets { context.delete(list[i]) }
                        try? context.save()
                    }
                }
            }

            Section {
                Text("Grado I: 0–5 · Grado II: 6–10 · Grado III: 11–20 · Grado IV: 21 o más. Las preguntas A (días con dolor) y B (intensidad) no suman puntos, pero ayudan a tu médico.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("MIDAS")
        .sheet(isPresented: $showForm) { form }
    }

    private func resultView(_ r: MidasResult) -> some View {
        let g = MidasGrade(score: r.score)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 16) {
                Text(g.roman)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 72, height: 72)
                    .background(g.color, in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text("Grado \(g.roman)").font(.title3.bold())
                    Text(g.label).foregroundStyle(.secondary)
                    Text("\(r.score) puntos · \(Fmt.dayYear(r.date))").font(.footnote).foregroundStyle(.secondary)
                }
            }
            Text("Días con dolor de cabeza: \(r.headacheDays) · intensidad media: \(r.painLevel)/10")
                .font(.subheadline)
        }
        .padding(.vertical, 6)
    }

    private func startForm() {
        answers = Array(repeating: 0, count: 5)
        headacheDays = 0
        painLevel = 5
        showForm = true
    }

    private var form: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Responde pensando en los últimos 3 meses (90 días).").foregroundStyle(.secondary)
                }
                ForEach(0..<5, id: \.self) { i in
                    Section("Pregunta \(i + 1)") {
                        Text(Self.questions[i])
                        Stepper(value: $answers[i], in: 0...90) {
                            Text("\(answers[i]) \(answers[i] == 1 ? "día" : "días")").monospacedDigit()
                        }
                    }
                }
                Section("Pregunta A") {
                    Text("¿Cuántos días tuviste dolor de cabeza?")
                    Stepper(value: $headacheDays, in: 0...90) {
                        Text("\(headacheDays) \(headacheDays == 1 ? "día" : "días")").monospacedDigit()
                    }
                }
                Section("Pregunta B") {
                    Text("En una escala de 0 a 10, ¿qué tan intenso fue el dolor en promedio?")
                    Stepper(value: $painLevel, in: 0...10) {
                        Text("\(painLevel) / 10").monospacedDigit()
                    }
                }
                Section {
                    let total = answers.reduce(0, +)
                    HStack {
                        Text("Puntaje")
                        Spacer()
                        Text("\(total) · grado \(MidasGrade(score: total).roman)").bold()
                    }
                }
            }
            .navigationTitle("Cuestionario MIDAS")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { showForm = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        context.insert(MidasResult(answers: answers, headacheDays: headacheDays, painLevel: painLevel))
                        try? context.save()
                        showForm = false
                    }
                }
            }
        }
    }
}
