import SwiftUI
import WidgetKit

@main
struct SeraMobileApp: App {
    @State private var store = GoalStore()

    var body: some Scene {
        WindowGroup {
            HomeView().environment(store).tint(SeraTheme.today).preferredColorScheme(.dark)
        }
    }
}

@Observable
final class GoalStore {
    private(set) var goals = GoalStorage.load()

    /// Also restyles every widget set to "Same as App".
    var style = GoalStorage.loadStyle() {
        didSet {
            guard style != oldValue else { return }
            GoalStorage.saveStyle(style)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    /// Adds the goal, or replaces the one with the same id.
    func save(_ goal: Goal) {
        if let index = goals.firstIndex(where: { $0.id == goal.id }) {
            goals[index] = goal
        } else {
            goals.append(goal)
        }
        persist()
    }

    func delete(_ goal: Goal) {
        goals.removeAll { $0.id == goal.id }
        persist()
    }

    private func persist() {
        GoalStorage.save(goals)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
