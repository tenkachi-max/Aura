import SwiftUI

enum HeadFace: String, CaseIterable, Identifiable {
    case front, back
    var id: String { rawValue }
    var label: String { self == .front ? "Delante" : "Detrás" }
}

enum HeadSide: String, CaseIterable, Hashable {
    case both, left, right
    var label: String {
        switch self {
        case .both: return "Ambos lados"
        case .left: return "Izquierdo"
        case .right: return "Derecho"
        }
    }
}

enum SideTag { case left, right, center }

/// Zonas de la cabeza en un lienzo de 100 × 140 unidades.
/// En la vista frontal, la izquierda de la pantalla es el lado DERECHO de la persona.
struct HeadZone: Identifiable {
    let id: String
    let name: String
    let group: String
    let tag: SideTag
    let front: CGRect?
    let back: CGRect?

    func rect(_ face: HeadFace) -> CGRect? { face == .front ? front : back }
    var isBackOnly: Bool { front == nil }

    static let all: [HeadZone] = [
        HeadZone(id: "crown", name: "Coronilla", group: "Coronilla", tag: .center,
                 front: CGRect(x: 0, y: 0, width: 100, height: 26), back: CGRect(x: 0, y: 0, width: 100, height: 30)),
        HeadZone(id: "forehead_r", name: "Frente (derecha)", group: "Frente", tag: .right,
                 front: CGRect(x: 0, y: 26, width: 50, height: 18), back: nil),
        HeadZone(id: "forehead_l", name: "Frente (izquierda)", group: "Frente", tag: .left,
                 front: CGRect(x: 50, y: 26, width: 50, height: 18), back: nil),
        HeadZone(id: "temple_r", name: "Sien derecha", group: "Sien", tag: .right,
                 front: CGRect(x: 0, y: 44, width: 24, height: 22), back: nil),
        HeadZone(id: "eye_r", name: "Ojo derecho", group: "Ojo", tag: .right,
                 front: CGRect(x: 24, y: 44, width: 21, height: 22), back: nil),
        HeadZone(id: "nose_bridge", name: "Puente de la nariz", group: "Puente de la nariz", tag: .center,
                 front: CGRect(x: 45, y: 44, width: 10, height: 22), back: nil),
        HeadZone(id: "eye_l", name: "Ojo izquierdo", group: "Ojo", tag: .left,
                 front: CGRect(x: 55, y: 44, width: 21, height: 22), back: nil),
        HeadZone(id: "temple_l", name: "Sien izquierda", group: "Sien", tag: .left,
                 front: CGRect(x: 76, y: 44, width: 24, height: 22), back: nil),
        HeadZone(id: "cheek_r", name: "Mejilla / seno derecho", group: "Mejilla / senos", tag: .right,
                 front: CGRect(x: 0, y: 66, width: 38, height: 22), back: nil),
        HeadZone(id: "nose", name: "Nariz", group: "Nariz", tag: .center,
                 front: CGRect(x: 38, y: 66, width: 24, height: 22), back: nil),
        HeadZone(id: "cheek_l", name: "Mejilla / seno izquierdo", group: "Mejilla / senos", tag: .left,
                 front: CGRect(x: 62, y: 66, width: 38, height: 22), back: nil),
        HeadZone(id: "jaw", name: "Mandíbula / dientes", group: "Mandíbula / dientes", tag: .center,
                 front: CGRect(x: 0, y: 88, width: 100, height: 28), back: nil),
        HeadZone(id: "occipital_l", name: "Parte posterior izquierda", group: "Parte posterior", tag: .left,
                 front: nil, back: CGRect(x: 0, y: 30, width: 50, height: 46)),
        HeadZone(id: "occipital_r", name: "Parte posterior derecha", group: "Parte posterior", tag: .right,
                 front: nil, back: CGRect(x: 50, y: 30, width: 50, height: 46)),
        HeadZone(id: "nape", name: "Nuca", group: "Nuca", tag: .center,
                 front: nil, back: CGRect(x: 0, y: 76, width: 100, height: 40)),
        HeadZone(id: "neck", name: "Cuello", group: "Cuello", tag: .center,
                 front: CGRect(x: 0, y: 116, width: 100, height: 24), back: CGRect(x: 0, y: 116, width: 100, height: 24)),
    ]

    static func zone(_ id: String) -> HeadZone? { all.first { $0.id == id } }
    static func zones(for face: HeadFace) -> [HeadZone] { all.filter { $0.rect(face) != nil } }

    static func side(for ids: [String]) -> HeadSide? {
        let tags = ids.compactMap { zone($0)?.tag }
        guard !tags.isEmpty else { return nil }
        let hasLeft = tags.contains(.left)
        let hasRight = tags.contains(.right)
        if hasLeft && !hasRight { return .left }
        if hasRight && !hasLeft { return .right }
        return .both
    }
}

enum HeadGeometry {
    static let size = CGSize(width: 100, height: 140)

    static let head: Path = Path(ellipseIn: CGRect(x: 8, y: 4, width: 84, height: 112))
        .union(Path(roundedRect: CGRect(x: 32, y: 96, width: 36, height: 44), cornerRadius: 8))

    static func path(for zone: HeadZone, face: HeadFace) -> Path {
        guard let r = zone.rect(face) else { return Path() }
        return Path(r).intersection(head)
    }

    static func features(_ face: HeadFace) -> Path {
        var p = Path()
        if face == .front {
            p.move(to: CGPoint(x: 29, y: 56)); p.addQuadCurve(to: CGPoint(x: 41, y: 56), control: CGPoint(x: 35, y: 60))
            p.move(to: CGPoint(x: 59, y: 56)); p.addQuadCurve(to: CGPoint(x: 71, y: 56), control: CGPoint(x: 65, y: 60))
            p.move(to: CGPoint(x: 50, y: 62)); p.addLine(to: CGPoint(x: 47, y: 76)); p.addLine(to: CGPoint(x: 52, y: 77))
            p.move(to: CGPoint(x: 42, y: 96)); p.addQuadCurve(to: CGPoint(x: 58, y: 96), control: CGPoint(x: 50, y: 100))
        } else {
            p.move(to: CGPoint(x: 50, y: 8)); p.addLine(to: CGPoint(x: 50, y: 28))
            p.move(to: CGPoint(x: 36, y: 112)); p.addQuadCurve(to: CGPoint(x: 64, y: 112), control: CGPoint(x: 50, y: 116))
        }
        return p
    }
}

/// Mapa de la cabeza: se puede tocar para elegir zonas o mostrar un mapa de calor.
struct HeadMapView: View {
    let face: HeadFace
    var selected: Set<String> = []
    var heat: [String: Int] = [:]
    var onTap: ((String) -> Void)? = nil

    var body: some View {
        GeometryReader { geo in
            let scale = min(geo.size.width / HeadGeometry.size.width, geo.size.height / HeadGeometry.size.height)
            let ox = (geo.size.width - HeadGeometry.size.width * scale) / 2
            let oy = (geo.size.height - HeadGeometry.size.height * scale) / 2
            let transform = CGAffineTransform(translationX: ox, y: oy).scaledBy(x: scale, y: scale)
            let maxHeat = max(1, heat.values.max() ?? 1)

            Canvas { ctx, _ in
                let head = HeadGeometry.head.applying(transform)
                ctx.fill(head, with: .color(Theme.skin))
                for zone in HeadZone.zones(for: face) {
                    let p = HeadGeometry.path(for: zone, face: face).applying(transform)
                    if selected.contains(zone.id) {
                        ctx.fill(p, with: .color(Theme.rose.opacity(0.85)))
                    } else if let n = heat[zone.id], n > 0 {
                        ctx.fill(p, with: .color(Theme.rose.opacity(0.15 + 0.7 * Double(n) / Double(maxHeat))))
                    }
                    ctx.stroke(p, with: .color(Color.secondary.opacity(0.45)),
                               style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                ctx.stroke(HeadGeometry.features(face).applying(transform),
                           with: .color(Color.primary.opacity(0.35)),
                           style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                ctx.stroke(head, with: .color(Color.primary.opacity(0.25)), lineWidth: 1.5)
            }
            .contentShape(Rectangle())
            .onTapGesture { location in
                guard let onTap else { return }
                let p = CGPoint(x: (location.x - ox) / scale, y: (location.y - oy) / scale)
                guard HeadGeometry.head.contains(p) else { return }
                if let zone = HeadZone.zones(for: face).first(where: { $0.rect(face)?.contains(p) == true }) {
                    onTap(zone.id)
                }
            }
        }
        .aspectRatio(HeadGeometry.size.width / HeadGeometry.size.height, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mapa de la cabeza, vista \(face.label.lowercased())")
    }
}
