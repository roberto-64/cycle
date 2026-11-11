import Foundation
import SwiftData

/// The starting categories. The user can add, rename and remove them in Settings.
enum DefaultCategories {
    /// (name, SF Symbol). "Altro" is last and is the fallback.
    static let all: [(name: String, symbol: String)] = [
        ("Streaming", "play.rectangle"),
        ("Musica", "music.note"),
        ("Software", "laptopcomputer"),
        ("Cloud", "cloud"),
        ("Giochi", "gamecontroller"),
        ("Notizie", "newspaper"),
        ("Salute e sport", "heart"),
        ("Casa", "house"),
        ("Assicurazioni", "checkmark.shield"),
        ("Altro", "ellipsis")
    ]
}

enum CategoryStore {
    /// Adds the starting categories the first time the app runs (only if there are none).
    static func seedIfNeeded(_ context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<Category>())) ?? 0
        guard count == 0 else { return }
        for (index, item) in DefaultCategories.all.enumerated() {
            let isLast = index == DefaultCategories.all.count - 1
            context.insert(Category(name: item.name,
                                    symbol: item.symbol,
                                    sortOrder: index,
                                    isFallback: isLast))
        }
        try? context.save()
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
