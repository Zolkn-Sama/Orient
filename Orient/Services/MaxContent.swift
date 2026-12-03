import AppKit

/// Illustrations et répliques de Max, embarquées depuis Orient/Max/ (contenu privé, non versionné).
/// Si elles sont absentes (build sans ces fichiers), l'app utilise un emoji et des répliques par défaut.
enum MaxContent {
    static let replies: [String] = {
        guard let url = Bundle.main.url(forResource: "RepliquesMax", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            return Mood.fallbackReplies
        }
        return Mood.parseReplies(text)
    }()

    static func reply(for rating: Int) -> String {
        replies[Mood.clamp(rating) - 1]
    }

    private static var cache: [String: NSImage] = [:]

    static func image(named name: String) -> NSImage? {
        if let cached = cache[name] { return cached }
        guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
              let image = NSImage(contentsOf: url) else { return nil }
        cache[name] = image
        return image
    }
}
