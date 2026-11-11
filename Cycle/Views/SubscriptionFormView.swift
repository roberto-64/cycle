import SwiftUI
import SwiftData

/// The form to add a subscription, or to change one (pass `subscription`).
struct SubscriptionFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Category.sortOrder) private var categories: [Category]

    let subscription: Subscription?

    private enum CycleChoice {
        case monthly
        case yearly
        case custom
    }

    @State private var loaded = false
    @State private var name = ""
    @State private var amountText = ""
    @State private var choice: CycleChoice = .monthly
    @State private var customEvery = 1
    @State private var customUnit: CycleUnit = .month
    @State private var firstDate = Date.now
    @State private var category: Category?
    @State private var paymentMethod = ""
    @State private var isTrial = false
    @State private var trialEnd = Date.now
    @State private var reminderEnabled = true
    @State private var reminderDays = 1
    @State private var notes = ""
    @State private var confirmDelete = false

    init(subscription: Subscription? = nil) {
        self.subscription = subscription
    }

    private var isEditing: Bool {
        subscription != nil
    }

    private var isValid: Bool {
        let hasName = !name.trimmingCharacters(in: .whitespaces).isEmpty
        let amount = Money.parseCents(amountText) ?? 0
        return hasName && amount > 0
    }

    // MARK: Body

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        nameField
                        amountField
                        cycleField
                        dateField
                        categoryField
                        paymentField
                        trialField
                        reminderField
                        notesField
                        if isEditing {
                            deleteRow
                        }
                    }
                    .padding(.horizontal, Space.s2)
                }
                .scrollDismissesKeyboard(.interactively)
                saveButton
            }
        }
        .onAppear {
            loadIfNeeded()
        }
        .confirmationDialog("Eliminare «\(name)»?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Elimina", role: .destructive) {
                deleteSubscription()
            }
            Button("Annulla", role: .cancel) {}
        }
    }

    private var header: some View {
        HStack {
            Text(isEditing ? "Modifica abbonamento" : "Nuovo abbonamento")
                .serif(22)
                .foregroundStyle(Theme.ink)
            Spacer()
            Button("Chiudi") {
                dismiss()
            }
            .font(AppFont.sans(15))
            .foregroundStyle(Theme.ink)
        }
        .padding(.horizontal, Space.s2)
        .padding(.top, Space.s3)
        .padding(.bottom, Space.s1)
    }

    private var saveButton: some View {
        Button("Salva") {
            save()
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(!isValid)
        .opacity(isValid ? 1 : 0.4)
        .padding(.horizontal, Space.s2)
        .padding(.vertical, Space.s2)
    }

    // MARK: Fields (flat rows with a thin line under each)

    private func field<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            Text(label)
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Space.s2)
        .overlay(alignment: .bottom) {
            Hairline()
        }
    }

    private var nameField: some View {
        field("Nome") {
            TextField("Es. Netflix", text: $name)
                .font(AppFont.sans(15))
                .foregroundStyle(Theme.ink)
        }
    }

    private var amountField: some View {
        field("Importo") {
            HStack(spacing: Space.s1) {
                Text("€")
                    .font(AppFont.serif(17))
                    .foregroundStyle(Theme.mut)
                TextField("0,00", text: $amountText)
                    .keyboardType(.decimalPad)
                    .font(AppFont.serif(17))
                    .foregroundStyle(Theme.ink)
            }
        }
    }

    private var cycleField: some View {
        field("Ciclo") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Space.s1) {
                    ChipButton(title: "Mensile", selected: choice == .monthly) {
                        choice = .monthly
                    }
                    ChipButton(title: "Annuale", selected: choice == .yearly) {
                        choice = .yearly
                    }
                    ChipButton(title: "Personalizzato", selected: choice == .custom) {
                        choice = .custom
                    }
                }
            }
            if choice == .custom {
                Stepper(value: $customEvery, in: 1...99) {
                    Text("Ogni \(customEvery)")
                        .font(AppFont.sans(15))
                        .foregroundStyle(Theme.ink)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Space.s1) {
                        ForEach(CycleUnit.allCases, id: \.self) { unit in
                            ChipButton(title: unit.label(count: customEvery), selected: customUnit == unit) {
                                customUnit = unit
                            }
                        }
                    }
                }
            }
        }
    }

    private var dateField: some View {
        field("Data del primo pagamento") {
            HStack {
                DatePicker("", selection: $firstDate, displayedComponents: .date)
                    .labelsHidden()
                Spacer()
            }
        }
    }

    private var categoryField: some View {
        field("Categoria") {
            Menu {
                ForEach(categories) { item in
                    Button {
                        category = item
                    } label: {
                        Label(item.name, systemImage: item.symbol)
                    }
                }
            } label: {
                HStack(spacing: Space.s1) {
                    Image(systemName: category?.symbol ?? "ellipsis")
                        .font(AppFont.sans(17))
                    Text(category?.name ?? "Scegli")
                        .font(AppFont.sans(15))
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(AppFont.sans(13))
                        .foregroundStyle(Theme.mut)
                }
                .foregroundStyle(Theme.ink)
            }
        }
    }

    private var paymentField: some View {
        field("Metodo di pagamento") {
            TextField("Es. Carta, PayPal", text: $paymentMethod)
                .font(AppFont.sans(15))
                .foregroundStyle(Theme.ink)
        }
    }

    private var trialField: some View {
        VStack(alignment: .leading, spacing: 0) {
            field("Prova gratuita") {
                Toggle("È una prova gratuita", isOn: $isTrial)
                    .font(AppFont.sans(15))
                    .foregroundStyle(Theme.ink)
            }
            if isTrial {
                field("Fine della prova") {
                    HStack {
                        DatePicker("", selection: $trialEnd, displayedComponents: .date)
                            .labelsHidden()
                        Spacer()
                    }
                }
            }
        }
    }

    private var reminderText: String {
        switch reminderDays {
        case 0: return "Il giorno stesso"
        case 1: return "1 giorno prima"
        default: return "\(reminderDays) giorni prima"
        }
    }

    private var reminderField: some View {
        field("Promemoria") {
            Toggle("Avvisami prima del rinnovo", isOn: $reminderEnabled)
                .font(AppFont.sans(15))
                .foregroundStyle(Theme.ink)
            if reminderEnabled {
                Stepper(value: $reminderDays, in: 0...30) {
                    Text(reminderText)
                        .font(AppFont.sans(15))
                        .foregroundStyle(Theme.ink)
                }
            }
        }
    }

    private var notesField: some View {
        field("Note") {
            TextField("Facoltative", text: $notes, axis: .vertical)
                .lineLimit(1...4)
                .font(AppFont.sans(15))
                .foregroundStyle(Theme.ink)
        }
    }

    private var deleteRow: some View {
        Button {
            Haptics.warning()
            confirmDelete = true
        } label: {
            HStack(spacing: Space.s2) {
                Image(systemName: "trash")
                    .font(AppFont.sans(17))
                Text("Elimina abbonamento")
                    .font(AppFont.sans(15))
                Spacer()
            }
            .foregroundStyle(Theme.ink)
            .padding(.vertical, Space.s2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Loading and saving

    private func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        trialEnd = Calendar.current.date(byAdding: .day, value: 7, to: Date.now) ?? Date.now
        if let existing = subscription {
            name = existing.name
            amountText = Money.editText(cents: existing.amountCents)
            firstDate = existing.firstPaymentDate
            category = existing.category
            paymentMethod = existing.paymentMethod
            isTrial = existing.isTrial
            if let end = existing.trialEndDate {
                trialEnd = end
            }
            reminderEnabled = existing.reminderEnabled
            reminderDays = existing.reminderDaysBefore
            notes = existing.notes
            if existing.cycleEvery == 1 && existing.cycleUnit == .month {
                choice = .monthly
            } else if existing.cycleEvery == 1 && existing.cycleUnit == .year {
                choice = .yearly
            } else {
                choice = .custom
                customEvery = existing.cycleEvery
                customUnit = existing.cycleUnit
            }
        }
        if category == nil {
            category = categories.first(where: { $0.isFallback })
        }
    }

    private func save() {
        guard let cents = Money.parseCents(amountText), cents > 0 else { return }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        let unit: CycleUnit
        let every: Int
        switch choice {
        case .monthly:
            unit = .month
            every = 1
        case .yearly:
            unit = .year
            every = 1
        case .custom:
            unit = customUnit
            every = customEvery
        }

        let target: Subscription
        if let existing = subscription {
            target = existing
        } else {
            target = Subscription(name: trimmed, amountCents: cents)
            modelContext.insert(target)
        }
        target.name = trimmed
        target.amountCents = cents
        target.cycleEvery = every
        target.cycleUnit = unit
        target.firstPaymentDate = firstDate
        target.category = category ?? categories.first(where: { $0.isFallback })
        target.paymentMethod = paymentMethod.trimmingCharacters(in: .whitespaces)
        target.isTrial = isTrial
        target.trialEndDate = isTrial ? trialEnd : nil
        target.reminderEnabled = reminderEnabled
        target.reminderDaysBefore = reminderDays
        target.notes = notes
        try? modelContext.save()
        Haptics.success()
        dismiss()
    }

    private func deleteSubscription() {
        guard let existing = subscription else { return }
        modelContext.delete(existing)
        try? modelContext.save()
        dismiss()
    }
}
