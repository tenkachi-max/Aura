import Foundation

struct Option: Identifiable, Hashable {
    let name: String
    let icon: String
    var id: String { name }
}

/// Opciones predefinidas. El usuario puede añadir las suyas desde cada pantalla.
enum Catalog {
    static let symptoms: [Option] = [
        Option(name: "Sensibilidad a la luz", icon: "sun.max"),
        Option(name: "Sensibilidad al ruido", icon: "ear"),
        Option(name: "Náuseas", icon: "face.dashed"),
        Option(name: "Vómitos", icon: "drop"),
        Option(name: "Aura", icon: "sparkles"),
        Option(name: "Mareos", icon: "tornado"),
        Option(name: "Dolor de cuello", icon: "figure.mind.and.body"),
        Option(name: "Fatiga", icon: "battery.25"),
        Option(name: "Peor al moverse", icon: "figure.walk"),
        Option(name: "Sensibilidad a olores", icon: "nose"),
        Option(name: "Visión borrosa", icon: "eye.slash"),
        Option(name: "Congestión nasal", icon: "wind"),
        Option(name: "Dificultad para concentrarse", icon: "brain"),
        Option(name: "Irritabilidad", icon: "bolt.heart"),
    ]

    static let triggers: [Option] = [
        Option(name: "Estrés", icon: "brain.head.profile"),
        Option(name: "Falta de sueño", icon: "moon.zzz"),
        Option(name: "Dormir de más", icon: "bed.double"),
        Option(name: "Período / hormonas", icon: "drop.circle"),
        Option(name: "Saltarse una comida", icon: "fork.knife"),
        Option(name: "Deshidratación", icon: "drop.triangle"),
        Option(name: "Alcohol", icon: "wineglass"),
        Option(name: "Cafeína", icon: "cup.and.saucer"),
        Option(name: "Cambio de clima", icon: "cloud.sun.rain"),
        Option(name: "Calor", icon: "thermometer.sun"),
        Option(name: "Frío", icon: "snowflake"),
        Option(name: "Pantallas / luz intensa", icon: "display"),
        Option(name: "Ruido", icon: "speaker.wave.3"),
        Option(name: "Olores fuertes", icon: "aqi.medium"),
        Option(name: "Ejercicio intenso", icon: "figure.run"),
        Option(name: "Viaje en avión", icon: "airplane"),
        Option(name: "Chocolate", icon: "takeoutbag.and.cup.and.straw"),
        Option(name: "Queso curado", icon: "cart"),
    ]

    static let relief: [Option] = [
        Option(name: "Reposo en habitación oscura", icon: "lamp.desk"),
        Option(name: "Dormir", icon: "bed.double"),
        Option(name: "Comer algo", icon: "fork.knife"),
        Option(name: "Cafeína", icon: "cup.and.saucer"),
        Option(name: "Beber agua", icon: "drop"),
        Option(name: "Frío / hielo", icon: "snowflake"),
        Option(name: "Calor local", icon: "flame"),
        Option(name: "Masaje", icon: "hand.raised"),
        Option(name: "Ducha", icon: "shower"),
        Option(name: "Respiración / meditación", icon: "wind"),
        Option(name: "Aire fresco", icon: "leaf"),
    ]

    static let commonMeds: [(name: String, dose: String)] = [
        ("Ibuprofeno", "400 mg"),
        ("Paracetamol", "1 g"),
        ("Naproxeno", "550 mg"),
        ("Ketoprofeno", "100 mg"),
        ("Sumatriptán", "50 mg"),
        ("Eletriptán", "40 mg"),
    ]

    static let sexes = ["Mujer", "Hombre", "Otro", "Prefiero no decir"]
}
