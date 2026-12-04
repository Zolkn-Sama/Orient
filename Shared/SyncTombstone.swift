import Foundation
import SwiftData

/// Trace d'une suppression, pour qu'un élément supprimé sur un appareil ne revienne pas
/// au prochain échange avec un autre appareil qui l'a encore.
@Model
final class SyncTombstone {
    var id: UUID = UUID()
    /// « habit » ou « folder ».
    var kind: String = ""
    var deletedAt: Date = Date()

    init(id: UUID, kind: String, deletedAt: Date = .now) {
        self.id = id
        self.kind = kind
        self.deletedAt = deletedAt
    }
}
