import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Lets the user pick a backup file and restore it.
/// Order: pick file, check it is a real Cycle backup, ask for confirmation, then replace the data.
struct BackupImporterModifier: ViewModifier {
    @Binding var isPresented: Bool
    @Environment(\.modelContext) private var context
    @State private var pending: Data?
    @State private var confirm = false
    @State private var failed = false

    func body(content: Content) -> some View {
        content
            // Any file can be picked (a backup saved to iCloud Drive can be labelled in ways that grey out
            // a plain ".json" filter); the contents are checked below. The picker hands over a copy.
            .onChange(of: isPresented) { _, open in
                guard open else { return }
                isPresented = false
                FilesPicker.present(types: [.json, .data]) { url in handle(url) }
            }
            .confirmationDialog("Sostituire tutti i dati con questo backup?",
                                isPresented: $confirm,
                                titleVisibility: .visible) {
                Button("Sostituisci", role: .destructive) { apply() }
                Button("Annulla", role: .cancel) { pending = nil }
            } message: {
                Text("I dati attuali verranno cancellati.")
            }
            .alert("File non valido", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Questo file non è un backup di Cycle.")
            }
    }

    private func handle(_ url: URL) {
        let opened = url.startAccessingSecurityScopedResource()
        defer { if opened { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url), BackupService.decode(data) != nil else {
            failed = true
            return
        }
        pending = data
        confirm = true
    }

    private func apply() {
        guard let data = pending else { return }
        pending = nil
        if BackupService.restore(data, into: context) {
            Haptics.success()
        } else {
            failed = true
        }
    }
}

extension View {
    func backupImporter(isPresented: Binding<Bool>) -> some View {
        modifier(BackupImporterModifier(isPresented: isPresented))
    }
}
