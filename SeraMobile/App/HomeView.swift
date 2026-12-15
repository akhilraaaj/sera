import SwiftUI

struct HomeView: View {
    @Environment(GoalStore.self) private var store
    @AppStorage("sera.selection") private var selection = TimeEngine.yearID
    @State private var editor: GoalEditor.Mode?

    private let engine = TimeEngine()
    private let motion = Animation.snappy(duration: 0.22)

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { context in
                content(at: context.date)
            }
            // No title; inline so the bar keeps no room for one.
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("New end goal", systemImage: "plus") { editor = .new }
                        .tint(SeraTheme.past)
                }
            }
        }
        .foregroundStyle(SeraTheme.past)
        .sheet(item: $editor) { GoalEditor(mode: $0) }
        .onOpenURL { url in
            // sera://timeline/<id>, sent by tapping a widget.
            if url.host() == "timeline" { selection = url.lastPathComponent }
        }
    }

    private func content(at date: Date) -> some View {
        let current = engine.snapshot(id: selection, goals: store.goals, at: date)
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(spacing: 20) {
                    VStack(spacing: 4) {
                        Text(current.isYear ? "Year Calendar" : "Goal Calendar")
                            .font(.title3.bold())
                        Text(current.isYear ? "Every day of this year" : "Every day until your deadline")
                            .font(.subheadline)
                            .foregroundStyle(SeraTheme.muted)
                    }
                    CalendarView(snapshot: current, style: store.style, textSize: 15)
                        .frame(height: 430)
                    stylePicker
                }
                .padding(20)
                .background(SeraTheme.card)
                .roundedBorder(28)

                Text("Timelines")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 36)
                    .padding(.bottom, 12)

                Hairline()
                row(engine.yearSnapshot(at: date), title: "This year", selected: current.isYear)
                ForEach(store.goals) { goal in
                    let snapshot = engine.goalSnapshot(for: goal, at: date)
                    row(snapshot, title: goal.title, selected: current.id == snapshot.id, goal: goal)
                        .transition(.opacity)
                }

                Button { editor = .new } label: {
                    HStack(spacing: 8) {
                        Text("New end goal")
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                    }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(SeraTheme.background)
                    .padding(.horizontal, 22)
                    .frame(minHeight: 50)
                    .background(SeraTheme.past, in: .capsule)
                }
                .padding(.top, 28)
            }
            .buttonStyle(SoftPressStyle())
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 32)
            .animation(motion, value: current.id)
            .animation(motion, value: store.style)
            .animation(motion, value: store.goals)
        }
        .background(SeraTheme.background)
    }

    /// The system segmented control, so it looks and drags like the rest of iOS.
    private var stylePicker: some View {
        @Bindable var store = store
        return Picker("Style", selection: $store.style) {
            ForEach(VisualizationStyle.allCases) { Text($0.displayName).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.large)
        .sensoryFeedback(.selection, trigger: store.style)
    }

    private func row(_ snapshot: ProgressSnapshot, title: String, selected: Bool, goal: Goal? = nil) -> some View {
        HStack(spacing: 12) {
            Button { selection = snapshot.id } label: {
                HStack(spacing: 14) {
                    Circle().fill(selected ? SeraTheme.today : SeraTheme.future).frame(width: 8, height: 8)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title)
                            .font(.body.weight(.semibold))
                            .lineLimit(1)
                        Text(snapshot.spokenRemaining)
                            .font(.subheadline)
                            .foregroundStyle(SeraTheme.today)
                    }
                    Spacer(minLength: 8)
                    Text(snapshot.percent)
                        .font(.title3.weight(.semibold))
                }
                .monospacedDigit()
                .padding(.vertical, 14)
                .contentShape(.rect)
            }
            .accessibilityAddTraits(selected ? .isSelected : [])

            if let goal {
                Menu {
                    Button("Edit", systemImage: "pencil") { editor = .edit(goal) }
                    Button("Delete", systemImage: "trash", role: .destructive) { store.delete(goal) }
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(SeraTheme.muted)
                        .frame(width: 32, height: 44)
                        .contentShape(.rect)
                }
                .accessibilityLabel("Options for \(title)")
            }
        }
        .overlay(alignment: .bottom) { Hairline() }
    }
}

private extension View {
    /// Clips to iOS-style continuous corners and outlines them.
    func roundedBorder(_ radius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return clipShape(shape).overlay(shape.strokeBorder(SeraTheme.border))
    }
}

/// Dims gently while pressed instead of snapping.
private struct SoftPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

private struct Hairline: View {
    var body: some View { SeraTheme.border.frame(height: 1) }
}

struct GoalEditor: View {
    enum Mode: Identifiable {
        case new
        case edit(Goal)

        var id: String {
            switch self {
            case .new: "new"
            case .edit(let goal): goal.id.uuidString
            }
        }
    }

    @Environment(GoalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var goal: Goal
    private let isNew: Bool

    init(mode: Mode) {
        switch mode {
        case .new:
            let today = Calendar.current.startOfDay(for: .now)
            let end = Calendar.current.date(byAdding: .month, value: 3, to: today) ?? today
            _goal = State(initialValue: Goal(title: "", startDate: today, endDate: end))
            isNew = true
        case .edit(let existing):
            _goal = State(initialValue: existing)
            isNew = false
        }
    }

    /// Whole days only, matching the Mac app.
    private var normalized: Goal {
        var copy = goal
        copy.title = goal.title.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.startDate = Calendar.current.startOfDay(for: goal.startDate)
        copy.endDate = Calendar.current.startOfDay(for: goal.endDate)
        return copy
    }

    private var datesAreValid: Bool { normalized.endDate > normalized.startDate }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name this timeline", text: $goal.title)
                Section {
                    DatePicker("Start", selection: $goal.startDate, displayedComponents: .date)
                    DatePicker("End", selection: $goal.endDate, displayedComponents: .date)
                } footer: {
                    if !datesAreValid { Text("End date has to come after the start.") }
                }
            }
            .scrollContentBackground(.hidden)
            .background(SeraTheme.background)
            .navigationTitle(isNew ? "New end goal" : "Edit goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isNew ? "Add" : "Save") {
                        store.save(normalized)
                        dismiss()
                    }
                    .disabled(normalized.title.isEmpty || !datesAreValid)
                }
            }
        }
    }
}
