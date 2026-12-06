import SwiftUI
import KLDebtPayoffCore

@main
struct KLDebtPayoffApp: App {
    @State private var app = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .tint(KL.primary)
        }
    }
}

/// App data for the screens. Wraps the shared core `DebtStore` (same storage keys and JSON as Android).
@MainActor @Observable
final class AppState {
    private let store: DebtStore
    private(set) var debts: [Debt]
    private(set) var trash: [Debt]

    init(prefs: PrefStorage = DefaultsPrefStorage()) {
        store = DebtStore(prefs)
        debts = store.debts
        trash = store.trash
    }

    private func sync() { debts = store.debts; trash = store.trash }

    func upsert(_ d: Debt) { store.upsert(d); sync() }
    func moveToTrash(_ id: String) { store.moveToTrash(id); sync() }
    func restore(_ id: String) { store.restore(id); sync() }
    func deleteForever(_ id: String) { store.deleteForever(id); sync() }
    func addEvent(_ debtId: String, _ e: DebtEvent) { store.addEvent(debtId, e); sync() }
    func removeEvent(_ debtId: String, _ eventId: String) { store.removeEvent(debtId, eventId); sync() }
}

struct RootView: View {
    @State private var path: [String] = []

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(path: $path)
                .navigationDestination(for: String.self) { id in DetailView(debtId: id) }
        }
    }
}
