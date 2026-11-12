import Foundation
import SwiftData

/// The starting categories. The user can add, rename and remove them in Settings.
enum DefaultCategories {
    /// (name, SF Symbol, colour = position in `CategoryPalette`). "Altro" is last and is the fallback.
    static let all: [(name: String, symbol: String, color: Int)] = [
        ("Streaming", "play.rectangle", 1),
        ("Musica", "music.note", 2),
        ("Software", "laptopcomputer", 6),
        ("Cloud", "cloud", 4),
        ("Giochi", "gamecontroller", 3),
        ("Notizie", "newspaper", 7),
        ("Salute e sport", "heart", 0),
        ("Casa", "house", 5),
        ("Assicurazioni", "checkmark.shield", 8),
        ("Altro", "ellipsis", 9)
    ]
}

enum CategoryStore {
    /// Adds the starting categories the first time the app runs (only if there are none).
    static func seedIfNeeded(_ context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<Category>())) ?? 0
        guard count == 0 else {
            assignMissingColors(context)
            return
        }
        for (index, item) in DefaultCategories.all.enumerated() {
            let isLast = index == DefaultCategories.all.count - 1
            context.insert(Category(name: item.name,
                                    symbol: item.symbol,
                                    sortOrder: index,
                                    isFallback: isLast,
                                    colorIndex: item.color))
        }
        try? context.save()
    }

    /// Categories made before colours existed (or restored from an old backup) have none yet:
    /// the starting ones get their own colour, any other one gets a colour by position.
    static func assignMissingColors(_ context: ModelContext) {
        guard let all = try? context.fetch(FetchDescriptor<Category>()) else { return }
        var changed = false
        for category in all where category.colorIndex < 0 {
            if category.isFallback {
                category.colorIndex = CategoryPalette.neutralIndex
            } else if let known = DefaultCategories.all.first(where: { $0.name == category.name }) {
                category.colorIndex = known.color
            } else {
                category.colorIndex = category.sortOrder % CategoryPalette.pickableCount
            }
            changed = true
        }
        if changed { try? context.save() }
    }

    /// Deletes a category. Its subscriptions move to the fallback category ("Altro").
    /// The fallback category itself cannot be deleted.
    static func delete(_ category: Category, in context: ModelContext) {
        guard !category.isFallback else { return }
        let fallback = (try? context.fetch(FetchDescriptor<Category>()))?.first(where: { $0.isFallback })
        for subscription in category.subscriptions {
            subscription.category = fallback
        }
        context.delete(category)
        try? context.save()
    }
}
