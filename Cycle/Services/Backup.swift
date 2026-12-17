import Foundation
import SwiftData
import SwiftUI
import UIKit

// MARK: - File format (JSON)
//
// One readable JSON file holds everything: the categories, the subscriptions and their payments.
// Subscriptions point at their category by position in `categories` (so two categories with the
// same name stay apart). Every field that was added after version 1 must be optional,
// so older backups always load.

struct BackupFile: Codable {
    var version: Int
    var exportedAt: Date
    var categories: [CategoryDTO]
    var subscriptions: [SubscriptionDTO]
}

struct CategoryDTO: Codable {
    var name: String
    var symbol: String
    var sortOrder: Int
    var isFallback: Bool
    /// Added after version 1 shipped: optional so older backups still load.
    var colorIndex: Int? = nil
}

struct SubscriptionDTO: Codable {
    var name: String
    var amountCents: Int
    var cycleEvery: Int
    var cycleUnitRaw: String
    var firstPaymentDate: Date
    var paymentMethod: String
    var reminderEnabled: Bool
    var reminderDaysBefore: Int
    var notes: String
    var isPaused: Bool
    var isTrial: Bool
    var trialEndDate: Date?
    var createdAt: Date
    /// When it was interrupted, or nil. Missing in backups made before interrupting existed (decodes as nil).
    var endedAt: Date?
    /// How many payments it has when paid only a fixed number of times, or nil. Missing in older backups (nil).
    var paymentLimit: Int?
    /// Build 21 (missing in older backups, decode as nil): the day a dated pause ends, the day it was last
    /// restarted, and whether a free trial simply ends.
    var pauseUntil: Date? = nil
    var restartedAt: Date? = nil
    var trialEndsAtEnd: Bool? = nil
    /// Position in `BackupFile.categories`, or nil when the subscription had no category.
    var categoryIndex: Int?
    var payments: [PaymentDTO]
}

struct PaymentDTO: Codable {
    var dueDate: Date
    var amountCents: Int
    var isPaid: Bool
    var paidDate: Date?
}

// MARK: - Service

enum BackupService {
    /// What counts as "the user's data": subscriptions and payments.
    /// The starting categories are not counted: they come back by themselves on an empty app.
    static func entryCount(_ context: ModelContext) -> Int {
        let subs = (try? context.fetchCount(FetchDescriptor<Subscription>())) ?? 0
        let pays = (try? context.fetchCount(FetchDescriptor<Payment>())) ?? 0
        return subs + pays
    }

    static func entryCount(_ file: BackupFile) -> Int {
        file.subscriptions.reduce(0) { $0 + 1 + $1.payments.count }
    }

    static func decode(_ data: Data) -> BackupFile? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(BackupFile.self, from: data)
    }

    /// Everything in the database as a JSON file, or nil if something went wrong.
    static func makeJSON(_ context: ModelContext) -> Data? {
        guard let categories = try? context.fetch(FetchDescriptor<Category>(sortBy: [SortDescriptor(\.sortOrder)])),
              let subscriptions = try? context.fetch(FetchDescriptor<Subscription>(sortBy: [SortDescriptor(\.createdAt)]))
        else { return nil }

        let categoryDTOs = categories.map {
            CategoryDTO(name: $0.name, symbol: $0.symbol, sortOrder: $0.sortOrder,
                        isFallback: $0.isFallback, colorIndex: $0.colorIndex)
        }

        var subscriptionDTOs: [SubscriptionDTO] = []
        for s in subscriptions {
            // Same object, so compare with ===.
            let index = categories.firstIndex { $0 === s.category }
            let payments = s.payments
                .sorted { $0.dueDate < $1.dueDate }
                .map { PaymentDTO(dueDate: $0.dueDate, amountCents: $0.amountCents, isPaid: $0.isPaid, paidDate: $0.paidDate) }
            subscriptionDTOs.append(SubscriptionDTO(
                name: s.name, amountCents: s.amountCents, cycleEvery: s.cycleEvery,
                cycleUnitRaw: s.cycleUnit.rawValue, firstPaymentDate: s.firstPaymentDate,
                paymentMethod: s.paymentMethod, reminderEnabled: s.reminderEnabled,
                reminderDaysBefore: s.reminderDaysBefore, notes: s.notes, isPaused: s.isPaused,
                isTrial: s.isTrial, trialEndDate: s.trialEndDate, createdAt: s.createdAt,
                endedAt: s.endedAt, paymentLimit: s.paymentLimit, pauseUntil: s.pauseUntil,
                restartedAt: s.restartedAt, trialEndsAtEnd: s.trialEndsAtEnd, categoryIndex: index, payments: payments))
        }

        let file = BackupFile(version: 1, exportedAt: Date(), categories: categoryDTOs, subscriptions: subscriptionDTOs)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? encoder.encode(file)
    }

    /// Replaces everything in the database with the contents of the backup.
    /// The file is fully read BEFORE anything is deleted, and a failed save is rolled back,
    /// so a bad file can never leave the app emptier than it was.
    /// What was there before is first saved as a safety copy in Files (see `AutoBackup.writeSafetyCopy`),
    /// so restoring the wrong file can be undone.
    static func restore(_ data: Data, into context: ModelContext) -> Bool {
        guard let file = decode(data) else { return false }
        AutoBackup.writeSafetyCopy(context)

        // Remove what is there now.
        if let existing = try? context.fetch(FetchDescriptor<Subscription>()) {
            for s in existing { context.delete(s) }   // its payments go with it (cascade)
        }
        if let existing = try? context.fetch(FetchDescriptor<Category>()) {
            for c in existing { context.delete(c) }
        }

        // Categories first, kept in file order so `categoryIndex` points at the right one.
        var categories: [Category] = []
        for d in file.categories {
            let c = Category(name: d.name, symbol: d.symbol, sortOrder: d.sortOrder,
                         isFallback: d.isFallback, colorIndex: d.colorIndex ?? -1)
            context.insert(c)
            categories.append(c)
        }

        for d in file.subscriptions {
            let s = Subscription(name: d.name, amountCents: d.amountCents, cycleEvery: d.cycleEvery,
                                 cycleUnit: CycleUnit(rawValue: d.cycleUnitRaw) ?? .month,
                                 firstPaymentDate: d.firstPaymentDate)
            s.paymentMethod = d.paymentMethod
            s.reminderEnabled = d.reminderEnabled
            s.reminderDaysBefore = d.reminderDaysBefore
            s.notes = d.notes
            s.isPaused = d.isPaused
            s.isTrial = d.isTrial
            s.trialEndDate = d.trialEndDate
            s.createdAt = d.createdAt
            s.endedAt = d.endedAt
            s.paymentLimit = d.paymentLimit
            s.pauseUntil = d.pauseUntil
            s.restartedAt = d.restartedAt
            s.trialEndsAtEnd = d.trialEndsAtEnd ?? false
            context.insert(s)
            if let i = d.categoryIndex, categories.indices.contains(i) {
                s.category = categories[i]
            }
            for p in d.payments {
                let payment = Payment(dueDate: p.dueDate, amountCents: p.amountCents,
                                      isPaid: p.isPaid, paidDate: p.paidDate)
                context.insert(payment)
                payment.subscription = s
            }
        }

        do {
            try context.save()
        } catch {
            context.rollback()
            return false
        }
        // An old or hand-edited file may have no categories: put the starting ones back.
        CategoryStore.seedIfNeeded(context)
        return true
    }

    /// Writes the data to a temporary file so the share sheet can hand it over.
    static func tempFile(named name: String, data: Data) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do { try data.write(to: url, options: .atomic); return url } catch { return nil }
    }
}

// MARK: - Share sheet

/// Something to hand to the share sheet (Identifiable so it can drive a `.sheet(item:)`).
struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    /// Called when the sheet closes; `true` if the file was actually saved or sent.
    var onDone: (Bool) -> Void = { _ in }

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        vc.completionWithItemsHandler = { _, completed, _, _ in onDone(completed) }
        return vc
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
