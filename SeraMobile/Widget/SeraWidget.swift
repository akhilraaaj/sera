import AppIntents
import SwiftUI
import WidgetKit

@main
struct SeraWidgetBundle: WidgetBundle {
    var body: some Widget { SeraWidget() }
}

struct SeraWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "SeraProgress", intent: ProgressIntent.self, provider: Provider()) { entry in
            SeraWidgetView(entry: entry)
                .environment(\.colorScheme, .dark)
                .containerBackground(SeraTheme.widgetBackground, for: .widget)
                .widgetURL(URL(string: "sera://timeline/\(entry.snapshot.id)"))
        }
        .configurationDisplayName("Progress")
        .description("Every day of the year, or of one of your goals, as dots.")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryCircular, .accessoryRectangular, .accessoryInline,
        ])
    }
}

struct SeraWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: ProgressEntry

    var body: some View {
        switch family {
        case .accessoryCircular: CircularProgressView(snapshot: entry.snapshot)
        case .accessoryRectangular: RectangularProgressView(snapshot: entry.snapshot)
        case .accessoryInline: Text("\(entry.snapshot.title) · \(entry.snapshot.percent) · \(entry.snapshot.remainingText)")
        default: CalendarView(snapshot: entry.snapshot, style: entry.style)
        }
    }
}

// MARK: - Timeline

struct ProgressEntry: TimelineEntry {
    var date: Date
    var snapshot: ProgressSnapshot
    var style: VisualizationStyle
}

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ProgressEntry {
        ProgressEntry(date: .now, snapshot: TimeEngine().yearSnapshot(at: .now), style: GoalStorage.loadStyle())
    }

    func snapshot(for configuration: ProgressIntent, in context: Context) async -> ProgressEntry {
        entry(for: configuration, goals: GoalStorage.load(), at: .now)
    }

    /// One entry now, then one on each hour for two days. Day counts roll over
    /// at midnight, and iOS only has to wake the widget every other day.
    func timeline(for configuration: ProgressIntent, in context: Context) async -> Timeline<ProgressEntry> {
        let goals = GoalStorage.load()
        let now = Date.now
        var dates = [now]
        if let hour = Calendar.current.nextDate(
            after: now, matching: DateComponents(minute: 0, second: 0), matchingPolicy: .nextTime
        ) {
            dates += (0..<48).map { hour.addingTimeInterval(Double($0) * 3600) }
        }
        return Timeline(entries: dates.map { entry(for: configuration, goals: goals, at: $0) }, policy: .atEnd)
    }

    private func entry(for configuration: ProgressIntent, goals: [Goal], at date: Date) -> ProgressEntry {
        ProgressEntry(
            date: date,
            snapshot: TimeEngine().snapshot(id: configuration.timeline?.id, goals: goals, at: date),
            style: configuration.appearance.visualization ?? GoalStorage.loadStyle()
        )
    }
}

// MARK: - Configuration (long-press the widget, then Edit Widget)

struct ProgressIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Progress"
    static let description = IntentDescription("Choose a timeline and how it is drawn.")

    @Parameter(title: "Timeline") var timeline: TimelineEntity?
    @Parameter(title: "Style", default: .app) var appearance: StyleOption
}

enum StyleOption: String, AppEnum {
    /// Follows the style picked in the app.
    case app
    case days, ring, linear, gauge

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Style"
    static let caseDisplayRepresentations: [StyleOption: DisplayRepresentation] = [
        .app: "Same as App", .days: "Days", .ring: "Ring", .linear: "Linear", .gauge: "Gauge",
    ]

    /// Nil when the widget follows the app.
    var visualization: VisualizationStyle? { VisualizationStyle(rawValue: rawValue) }
}

struct TimelineEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Timeline"
    static let defaultQuery = TimelineQuery()

    var id: String
    var title: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(title)") }

    static let year = TimelineEntity(id: TimeEngine.yearID, title: "This Year")
}

struct TimelineQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [TimelineEntity] {
        all.filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [TimelineEntity] { all }

    func defaultResult() async -> TimelineEntity? { .year }

    private var all: [TimelineEntity] {
        [.year] + GoalStorage.load().map { TimelineEntity(id: $0.id.uuidString, title: $0.title) }
    }
}
