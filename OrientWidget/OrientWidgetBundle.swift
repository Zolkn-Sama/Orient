import SwiftUI
import WidgetKit

@main
struct OrientWidgetBundle: WidgetBundle {
    var body: some Widget {
        HabitWidget()
        ProgressWidget()
        HistoryWidget()
        #if os(iOS)
        LockScreenWidget()
        #endif
        if #available(macOS 26.0, iOS 18.0, *) {
            NextHabitControl()
        }
    }
}
