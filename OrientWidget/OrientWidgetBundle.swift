import SwiftUI
import WidgetKit

@main
struct OrientWidgetBundle: WidgetBundle {
    var body: some Widget {
        HabitWidget()
        ProgressWidget()
        HistoryWidget()
        if #available(macOS 26.0, *) {
            NextHabitControl()
        }
    }
}
