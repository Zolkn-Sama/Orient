import Foundation

/// Règles des gels de série : un jour prévu manqué consomme un gel au lieu de casser la série.
nonisolated struct FreezeRules: Equatable, Sendable {
    var enabled: Bool
    /// Un gel est gagné tous les `earnEvery` jours réussis d'affilée.
    var earnEvery: Int
    /// Nombre maximum de gels en réserve.
    var maxStock: Int
    /// Gels offerts au départ.
    var startingStock: Int

    static let disabled = FreezeRules(enabled: false, earnEvery: 7, maxStock: 0, startingStock: 0)
    static let standard = FreezeRules(enabled: true, earnEvery: 7, maxStock: 2, startingStock: 1)
}

/// Réglages partagés app + widget (UserDefaults de l'App Group).
nonisolated enum AppSettings {
    enum Key {
        static let freezesEnabled = "freezesEnabled"
        static let freezeEarnEvery = "freezeEarnEvery"
        static let freezeMaxStock = "freezeMaxStock"
        static let firstWeekday = "firstWeekday"
        static let showUnscheduled = "showUnscheduled"
        static let celebrate = "celebrate"
        static let accentHex = "accentHex"
        static let sortByTime = "sortByTime"
        static let sortMode = "sortMode"
        static let groupByFolder = "groupByFolder"
        static let maxEnabled = "maxEnabled"
    }

    static var defaults: UserDefaults {
        UserDefaults(suiteName: SharedStore.appGroup) ?? .standard
    }

    static var freezeRules: FreezeRules {
        let d = defaults
        guard d.object(forKey: Key.freezesEnabled) as? Bool ?? true else { return .disabled }
        let maxStock = d.object(forKey: Key.freezeMaxStock) as? Int ?? FreezeRules.standard.maxStock
        return FreezeRules(
            enabled: true,
            earnEvery: max(1, d.object(forKey: Key.freezeEarnEvery) as? Int ?? FreezeRules.standard.earnEvery),
            maxStock: maxStock,
            startingStock: min(1, maxStock)
        )
    }

    /// 1 = dimanche, 2 = lundi (convention `Calendar`).
    static var firstWeekday: Int {
        defaults.object(forKey: Key.firstWeekday) as? Int ?? 2
    }

    static var accentHex: String {
        defaults.string(forKey: Key.accentHex) ?? "#34C759"
    }
}
