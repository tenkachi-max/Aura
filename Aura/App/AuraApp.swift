import SwiftUI
import SwiftData

@main
struct AuraApp: App {
    let container: ModelContainer
    @AppStorage("appearance") private var appearance = 0

    init() {
        let schema = Schema(AppSchema.models)
        do {
            // Sincroniza con iCloud usando el contenedor de CloudKit del entitlement.
            let cloud = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
            container = try ModelContainer(for: schema, configurations: [cloud])
        } catch {
            print("iCloud no disponible, se usa almacenamiento local: \(error)")
            let local = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
            do {
                container = try ModelContainer(for: schema, configurations: [local])
            } catch {
                fatalError("No se pudo abrir la base de datos: \(error)")
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .tint(Theme.rose)
                .environment(\.locale, Fmt.locale)
                .preferredColorScheme(appearance == 1 ? .light : appearance == 2 ? .dark : nil)
        }
        .modelContainer(container)
    }
}
