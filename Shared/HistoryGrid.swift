import SwiftUI

/// Une case de la grille d'historique.
nonisolated struct HistoryCell: Identifiable, Sendable {
    enum State: Sendable {
        case future, notScheduled, frozen
        /// Taux de réussite de 0 à 1.
        case progress(Double)
    }

    let id: Date
    let state: State
}

/// Construit des grilles « style GitHub » : colonnes = semaines, lignes = jours.
nonisolated enum HistoryBuilder {
    static func weeks(
        count weekCount: Int,
        now: Date,
        firstWeekday: Int,
        calendar baseCalendar: Calendar = .current,
        state: (Date) -> HistoryCell.State
    ) -> [[HistoryCell]] {
        var calendar = baseCalendar
        calendar.firstWeekday = firstWeekday
        let today = calendar.startOfDay(for: now)
        let currentWeekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let firstWeekStart = calendar.date(byAdding: .weekOfYear, value: -(weekCount - 1), to: currentWeekStart) ?? currentWeekStart

        return (0..<weekCount).map { week in
            (0..<7).map { offset in
                let day = calendar.date(byAdding: .day, value: week * 7 + offset, to: firstWeekStart) ?? today
                return HistoryCell(id: day, state: day > today ? .future : state(day))
            }
        }
    }

    /// Taux de réussite global d'une journée sur plusieurs habitudes.
    static func overallState(
        on day: Date,
        records: [HabitRecord],
        calendar: Calendar = .current
    ) -> HistoryCell.State {
        let scheduled = records.filter {
            calendar.startOfDay(for: $0.createdAt) <= day
                && HabitSchedule.isScheduled(weekdays: $0.weekdays, on: day, calendar: calendar)
        }
        guard !scheduled.isEmpty else { return .notScheduled }
        let done = scheduled.filter {
            HabitSchedule.isDone(completions: $0.completions, on: day, target: $0.target, calendar: calendar)
        }
        return .progress(Double(done.count) / Double(scheduled.count))
    }
}

struct HistoryGridView: View {
    let weeks: [[HistoryCell]]
    let firstWeekday: Int
    let color: Color
    var showsLabels = true

    var body: some View {
        GeometryReader { proxy in
            let spacing: CGFloat = 3
            let labelWidth: CGFloat = showsLabels ? 14 : 0
            let columns = CGFloat(max(1, weeks.count))
            let side = max(2, min(
                (proxy.size.width - labelWidth - spacing * columns) / columns,
                (proxy.size.height - spacing * 6) / 7
            ))
            HStack(alignment: .top, spacing: spacing) {
                if showsLabels {
                    VStack(spacing: spacing) {
                        ForEach(HabitSchedule.orderedWeekdays(startingAt: firstWeekday), id: \.weekday) { day in
                            Text(day.initial)
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                                .frame(width: labelWidth, height: side)
                        }
                    }
                }
                ForEach(weeks.indices, id: \.self) { week in
                    VStack(spacing: spacing) {
                        ForEach(weeks[week]) { cell in
                            cellView(cell, side: side)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func cellView(_ cell: HistoryCell, side: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: side * 0.22)
        switch cell.state {
        case .frozen:
            shape.fill(Color.cyan.opacity(0.35))
                .frame(width: side, height: side)
                .overlay {
                    if side >= 12 {
                        Image(systemName: "snowflake").font(.system(size: side * 0.55)).foregroundStyle(.white)
                    }
                }
        default:
            shape.fill(Self.fill(for: cell.state, color: color))
                .frame(width: side, height: side)
        }
    }

    static func fill(for state: HistoryCell.State, color: Color) -> Color {
        switch state {
        case .future: Color.secondary.opacity(0.05)
        case .notScheduled: Color.secondary.opacity(0.1)
        case .frozen: Color.cyan.opacity(0.35)
        case .progress(let ratio) where ratio <= 0: Color.secondary.opacity(0.22)
        case .progress(let ratio): color.opacity(0.3 + 0.7 * min(1, ratio))
        }
    }
}

struct HistoryLegend: View {
    let color: Color
    var showsFreeze = false

    var body: some View {
        HStack(spacing: 4) {
            if showsFreeze {
                RoundedRectangle(cornerRadius: 2).fill(Color.cyan.opacity(0.35)).frame(width: 10, height: 10)
                Text("Gel").font(.caption2).foregroundStyle(.secondary)
                Spacer().frame(width: 8)
            }
            Text("Moins").font(.caption2).foregroundStyle(.secondary)
            ForEach([0.0, 0.25, 0.5, 0.75, 1.0], id: \.self) { value in
                RoundedRectangle(cornerRadius: 2)
                    .fill(HistoryGridView.fill(for: .progress(value), color: color))
                    .frame(width: 10, height: 10)
            }
            Text("Plus").font(.caption2).foregroundStyle(.secondary)
        }
    }
}
