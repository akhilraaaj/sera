import Foundation

/// Goals and the chosen style live in an App Group so the app and the widget read the same data.
/// The identifier must match both files in `Config/*.entitlements`.
enum GoalStorage {
    static let appGroup = "group.com.akhilraaaj.sera"
    private static let goalsKey = "sera.goals"
    private static let styleKey = "sera.style"

    private static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }

    static func load() -> [Goal] {
        guard let data = defaults.data(forKey: goalsKey) else { return [] }
        return (try? JSONDecoder().decode([Goal].self, from: data)) ?? []
    }

    static func loadStyle() -> VisualizationStyle {
        defaults.string(forKey: styleKey).flatMap(VisualizationStyle.init) ?? .days
    }

    static func saveStyle(_ style: VisualizationStyle) {
        defaults.set(style.rawValue, forKey: styleKey)
    }

    static func save(_ goals: [Goal]) {
        guard let data = try? JSONEncoder().encode(goals) else { return }
        defaults.set(data, forKey: goalsKey)
    }
}
