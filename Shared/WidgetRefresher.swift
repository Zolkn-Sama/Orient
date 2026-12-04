import WidgetKit

nonisolated enum WidgetRefresher {
    /// Recharge les widgets et les contrôles (macOS 26+).
    static func reloadAll() {
        WidgetCenter.shared.reloadAllTimelines()
        if #available(macOS 26.0, iOS 18.0, *) {
            ControlCenter.shared.reloadAllControls()
        }
    }
}
