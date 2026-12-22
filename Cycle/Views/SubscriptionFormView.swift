import SwiftUI
import SwiftData

/// The form to add a subscription, or to change one (pass `subscription`).
///
/// It is a sheet that slides up over Home and does NOT cover the whole screen (about three quarters high;
/// drag it up for the full height, and it grows by itself when the keyboard comes up).
/// Playful on purpose: a live preview of the real list row that fills in while you type, quick name
/// suggestions, a huge amount, colourful bouncy category tiles, pill buttons, confetti on save.
/// The rarely used fields are folded under "Più dettagli".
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

    private enum WhenChoice {
        case today
        case tomorrow
        case custom
    }

    @State private var loaded = false
    @State private var name = ""
    @State private var amountText = ""
    @State private var choice: CycleChoice = .monthly
    @State private var customEvery = 1
    @State private var customUnit: CycleUnit = .month
    @State private var firstDate = Date.now
    @State private var whenChoice: WhenChoice = .today
    @State private var category: Category?
    @State private var isTrial = false
    /// "Alla fine della prova": true = Finisce (renewal turned off; the default for a new trial), false = Diventa un
    /// abbonamento.
    @State private var trialEndsAtEnd = true
    @State private var trialEnd = Date.now
    @State private var reminderEnabled = true
    @State private var reminderDays = 1
    @State private var notes = ""
    /// "Quanto dura?": false = Si rinnova sempre, true = Per un periodo (a fixed number of payments).
    @State private var limited = false
    @State private var paymentCount = 1
    @State private var confirmDelete = false

    @State private var showMore = false
    /// True while the keyboard is up: shows the little "lower the keyboard" button next to Aggiungi.
    @State private var keyboardUp = false
    /// Little "jumps" of the preview when the category or the amount changes.
    @State private var tileBump = false
    @State private var amountBump = false
    @State private var saved = false

    /// False when opened from the detail page, which has its own "Elimina abbonamento" (build 21).
    private let allowsDelete: Bool

    init(subscription: Subscription? = nil, allowsDelete: Bool = true) {
        self.subscription = subscription
        self.allowsDelete = allowsDelete
    }

    private var isEditing: Bool {
        subscription != nil
    }

    private var amountCents: Int? {
        guard let cents = Money.parseCents(amountText), cents > 0 else { return nil }
        return cents
    }

    private var hasName: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var isValid: Bool {
        hasName && amountCents != nil
    }

    private var tint: Color {
        category?.tint ?? CategoryPalette.color(-1)
    }

    /// The cycle as chosen in the form.
    private var cycle: (every: Int, unit: CycleUnit) {
        switch choice {
        case .monthly: return (1, .month)
        case .yearly: return (1, .year)
        case .custom: return (customEvery, customUnit)
        }
    }

    // MARK: Body

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        preview
                        nameSection
                        amountSection
                        categorySection
                        cycleSection
                        whenSection
                        durationSection
                        moreSection
                        if isEditing && allowsDelete {
                            deleteRow
                        }
                    }
                    .padding(.horizontal, Space.s2)
                    .padding(.bottom, Space.s3)
                }
                .scrollDismissesKeyboard(.interactively)
                saveBar
            }
        }
        .presentationDetents([.fraction(0.88)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
        .presentationBackground(Theme.bg)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            withAnimation(Motion.spring) { keyboardUp = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(Motion.spring) { keyboardUp = false }
        }
        .onAppear {
            loadIfNeeded()
        }
        .confirmationDialog("Eliminare «\(name)»?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Elimina", role: .destructive) {
                deleteSubscription()
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Verrà eliminato anche tutto il suo storico dei pagamenti.")
        }
    }

    private var header: some View {
        HStack {
            Text(isEditing ? "Modifica abbonamento" : "Nuovo abbonamento")
                .serif(22)
                .foregroundStyle(Theme.ink)
            Spacer()
            // Round close button (same look as the keyboard-lowering one), turns a little when pressed.
            Button {
                Haptics.selection()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 36, height: 36)
                    .background(Theme.tag, in: Circle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Chiudi")
        }
        .padding(.horizontal, Space.s2)
        .padding(.top, Space.s3)
        .padding(.bottom, Space.s1)
    }

    // MARK: Live preview (the real list row, filled in while you type)

    private var preview: some View {
        let sample = Subscription(name: "", amountCents: 0,
                                  cycleEvery: cycle.every, cycleUnit: cycle.unit, firstPaymentDate: firstDate)
        return FormPreviewRow(
            name: hasName ? name.trimmingCharacters(in: .whitespaces) : "Il tuo abbonamento",
            hasName: hasName,
            details: "\(category?.name ?? "Altro") · \(sample.cycleLabel)",
            symbol: category?.symbol ?? "square.stack",
            tint: tint,
            ink: category?.tintInk ?? CategoryPalette.ink(-1),
            amountText: Money.string(Double(amountCents ?? 0)),
            hasAmount: amountCents != nil,
            nextText: limitedEndDay.map { EndText.string($0) } ?? RenewalText.string(days: sample.daysUntilRenewal()),
            tileScale: tileBump ? 1.22 : 1,
            amountScale: amountBump ? 1.2 : 1)
            .padding(.top, Space.s1)
    }

    // MARK: Sections

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(AppFont.sans(13))
            .foregroundStyle(Theme.mut)
    }

    private var nameSection: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            sectionLabel("Come si chiama?")
            TextField("Es. Netflix", text: $name)
                .font(AppFont.serif(28))
                .foregroundStyle(Theme.ink)
                .padding(.bottom, Space.s1)
                .overlay(alignment: .bottom) { Hairline() }
            if !hasName && !isEditing {
                suggestions
            }
        }
        .padding(.top, Space.s3)
    }

    private static let suggestionList: [(name: String, categoryName: String)] = [
        ("Netflix", "Streaming"),
        ("Spotify", "Musica"),
        ("iCloud+", "Cloud"),
        ("YouTube Premium", "Streaming"),
        ("Disney+", "Streaming"),
        ("Amazon Prime", "Streaming")
    ]

    /// One tap fills the name and picks the category.
    private var suggestions: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s1) {
                ForEach(Self.suggestionList, id: \.name) { item in
                    Button {
                        Haptics.selection()
                        name = item.name
                        if let match = categories.first(where: { $0.name == item.categoryName }) {
                            pickCategory(match)
                        }
                    } label: {
                        Text(item.name)
                            .font(AppFont.sans(15))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, Space.s2)
                            .frame(height: 36)
                            .background(Theme.tag, in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .padding(.top, Space.s0)
        .transition(.opacity)
    }

    private var amountSection: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            sectionLabel("Quanto costa?")
            HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
                Text("€")
                    .serif(32)
                    .foregroundStyle(Theme.mut)
                TextField("0,00", text: $amountText)
                    .keyboardType(.decimalPad)
                    .font(AppFont.serif(64))
                    .tracking(-0.64)
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .minimumScaleFactor(0.5)
                    .onChange(of: amountText) { _, _ in
                        jump($amountBump)
                    }
            }
            .padding(.bottom, Space.s1)
            .overlay(alignment: .bottom) { Hairline() }
        }
        .padding(.top, Space.s4)
    }

    /// Coloured tiles that bounce when picked.
    private var categorySection: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            sectionLabel("Che tipo di abbonamento è?")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Space.s1) {
                    ForEach(categories) { item in
                        categoryTile(item)
                    }
                }
                .padding(.vertical, Space.s0)
            }
            .padding(.horizontal, -Space.s2)
            .contentMargins(.horizontal, Space.s2, for: .scrollContent)
        }
        .padding(.top, Space.s4)
    }

    private func categoryTile(_ item: Category) -> some View {
        let selected = category?.persistentModelID == item.persistentModelID
        return Button {
            Haptics.selection()
            pickCategory(item)
        } label: {
            VStack(spacing: Space.s1) {
                Image(systemName: item.symbol)
                    .font(.system(size: 26, weight: .regular))
                    .foregroundStyle(item.tintInk)
                    .frame(height: 28)
                Text(item.name)
                    .font(AppFont.sans(11, selected ? .semibold : .regular))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, Space.s0)
            .padding(.vertical, 12)
            .frame(width: 84)
            .background(selected ? item.tint.opacity(0.7) : Theme.tag,
                        in: RoundedRectangle(cornerRadius: Radius.square, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.square, style: .continuous)
                    .stroke(selected ? item.tint : Color.clear, lineWidth: 2)
            )
            .scaleEffect(selected ? 1.06 : 1)
            .animation(Motion.press, value: selected)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(item.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var cycleSection: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            sectionLabel("Ogni quanto si rinnova?")
            HStack(spacing: Space.s1) {
                PillButton(title: "Ogni mese", selected: choice == .monthly) { choice = .monthly }
                PillButton(title: "Ogni anno", selected: choice == .yearly) { choice = .yearly }
                PillButton(title: "Altro…", selected: choice == .custom) { choice = .custom }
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
                            PillButton(title: unit.label(count: customEvery), selected: customUnit == unit) {
                                customUnit = unit
                            }
                        }
                    }
                }
            }
        }
        .animation(Motion.spring, value: choice)
        .padding(.top, Space.s3)
    }

    private var whenSection: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            sectionLabel("Primo pagamento")
            HStack(spacing: Space.s1) {
                PillButton(title: "Oggi", selected: whenChoice == .today) {
                    whenChoice = .today
                    firstDate = Date.now
                }
                PillButton(title: "Domani", selected: whenChoice == .tomorrow) {
                    whenChoice = .tomorrow
                    firstDate = Calendar.current.date(byAdding: .day, value: 1, to: Date.now) ?? Date.now
                }
                PillButton(title: "Scegli data…", selected: whenChoice == .custom) {
                    whenChoice = .custom
                }
            }
            if whenChoice == .custom {
                HStack {
                    DatePicker("", selection: $firstDate, displayedComponents: .date)
                        .labelsHidden()
                    Spacer()
                }
            }
        }
        .animation(Motion.spring, value: whenChoice)
        .padding(.top, Space.s3)
    }

    // MARK: Quanto dura? (renews for ever, or a fixed number of payments)

    /// A throwaway copy with the form's cycle, date and number of payments, to work out the dates shown.
    private var durationSample: Subscription {
        let sample = Subscription(name: "", amountCents: 0,
                                  cycleEvery: cycle.every, cycleUnit: cycle.unit, firstPaymentDate: firstDate)
        sample.paymentLimit = paymentCount
        return sample
    }

    /// The last day the last payment covers, when "Per un periodo" is chosen.
    private var limitedEndDay: Date? {
        limited ? durationSample.plannedEndDay : nil
    }

    /// "Ultimo pagamento il 14 dic · finisce il 13 gen"
    private var durationCaption: String {
        let sample = durationSample
        let last = sample.renewalDate(max(1, paymentCount) - 1)
        let lastText = last.formatted(.dateTime.day().month(.abbreviated)).replacingOccurrences(of: ".", with: "")
        guard let end = sample.plannedEndDay else { return "Ultimo pagamento il \(lastText)" }
        let endText = end.formatted(.dateTime.day().month(.abbreviated)).replacingOccurrences(of: ".", with: "")
        return "Ultimo pagamento il \(lastText) · finisce il \(endText)"
    }

    private var durationSection: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            sectionLabel("Quanto dura?")
            HStack(spacing: Space.s1) {
                PillButton(title: "Si rinnova sempre", selected: !limited) { limited = false }
                PillButton(title: "Per un periodo", selected: limited) { limited = true }
            }
            if limited {
                Stepper(value: $paymentCount, in: 1...99) {
                    Text(paymentCount == 1 ? "1 pagamento" : "\(paymentCount) pagamenti")
                        .font(AppFont.sans(15))
                        .foregroundStyle(Theme.ink)
                        .monospacedDigit()
                }
                Text(durationCaption)
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
                    .monospacedDigit()
            }
        }
        .animation(Motion.spring, value: limited)
        .padding(.top, Space.s3)
    }

    // MARK: More details (folded away)

    private var moreSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                Haptics.selection()
                withAnimation(Motion.bounce) { showMore.toggle() }
            } label: {
                HStack {
                    Text("Più dettagli")
                        .font(AppFont.sans(15))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(AppFont.sans(15))
                        .foregroundStyle(Theme.mut)
                        .rotationEffect(.degrees(showMore ? 180 : 0))
                }
                .frame(minHeight: 56)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle(scale: 0.98))

            if showMore {
                VStack(alignment: .leading, spacing: 0) {
                    detailField("Prova gratuita") {
                        Toggle("È una prova gratuita", isOn: $isTrial.animation(Motion.spring))
                            .toggleStyle(BounceToggleStyle())
                            .font(AppFont.sans(15))
                            .foregroundStyle(Theme.ink)
                        if isTrial {
                            VStack(alignment: .leading, spacing: Space.s1) {
                                HStack {
                                    Text("Fine della prova")
                                        .font(AppFont.sans(15))
                                        .foregroundStyle(Theme.ink)
                                    Spacer()
                                    DatePicker("", selection: $trialEnd, displayedComponents: .date)
                                        .labelsHidden()
                                }
                                Text("Alla fine della prova")
                                    .font(AppFont.sans(13))
                                    .foregroundStyle(Theme.mut)
                                    .padding(.top, Space.s1)
                                HStack(spacing: Space.s1) {
                                    PillButton(title: "Finisce", selected: trialEndsAtEnd) { trialEndsAtEnd = true }
                                    PillButton(title: "Diventa un abbonamento", selected: !trialEndsAtEnd) { trialEndsAtEnd = false }
                                }
                            }
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    detailField("Promemoria") {
                        Toggle("Avvisami prima del rinnovo", isOn: $reminderEnabled.animation(Motion.spring))
                            .toggleStyle(BounceToggleStyle())
                            .font(AppFont.sans(15))
                            .foregroundStyle(Theme.ink)
                        if reminderEnabled {
                            Stepper(value: $reminderDays, in: 0...30) {
                                Text(reminderText)
                                    .font(AppFont.sans(15))
                                    .foregroundStyle(Theme.ink)
                            }
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    detailField("Note") {
                        TextField("Facoltative", text: $notes, axis: .vertical)
                            .lineLimit(1...4)
                            .font(AppFont.sans(15))
                            .foregroundStyle(Theme.ink)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .tint(Accents.preset(UserDefaults.standard.string(forKey: "accent") ?? "forest").color)
        .overlay(alignment: .top) { Hairline() }
        .padding(.top, Space.s4)
    }

    private func detailField<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            Text(label)
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Space.s2)
        .overlay(alignment: .top) { Hairline() }
    }

    private var reminderText: String {
        switch reminderDays {
        case 0: return "Il giorno stesso"
        case 1: return "1 giorno prima"
        default: return "\(reminderDays) giorni prima"
        }
    }

    private var deleteRow: some View {
        Button {
            Haptics.soft(0.5)
            confirmDelete = true
        } label: {
            HStack(spacing: Space.s2) {
                Image(systemName: "trash")
                    .font(AppFont.sans(17))
                Text("Elimina abbonamento")
                    .font(AppFont.sans(15))
                Spacer()
            }
            .foregroundStyle(Theme.danger)
            .padding(.vertical, Space.s2)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(scale: 0.98))
        .overlay(alignment: .top) { Hairline() }
    }

    // MARK: Save button (pinned, lights up when name and amount are there)

    private var saveBar: some View {
        HStack(spacing: Space.s1) {
            if keyboardUp {
                lowerKeyboardButton
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            }
            ZStack {
                Button {
                    save()
                } label: {
                    Text(saved ? "Aggiunto!" : (isEditing ? "Salva" : "Aggiungi"))
                        .font(AppFont.sans(17, .semibold))
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!isValid || saved)
                .opacity(isValid ? 1 : 0.4)
                .animation(Motion.spring, value: isValid)
                if saved && !isEditing && !Motion.reduced {
                    ConfettiBurst(colors: [tint, Accents.preset(UserDefaults.standard.string(forKey: "accent") ?? "forest").color,
                                           CategoryPalette.color(5), CategoryPalette.color(1), CategoryPalette.color(2), CategoryPalette.color(3)])
                }
            }
        }
        .padding(.horizontal, Space.s2)
        .padding(.top, Space.s2)
        .padding(.bottom, Space.s1)
        .background(Theme.bg)
        .overlay(alignment: .top) { Hairline() }
    }

    /// Round button with a down arrow: lowers the keyboard.
    private var lowerKeyboardButton: some View {
        Button {
            Haptics.selection()
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        } label: {
            Image(systemName: "chevron.down")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 48, height: 48)
                .background(Theme.tag, in: Circle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Abbassa la tastiera")
    }

    // MARK: Small helpers

    private func pickCategory(_ item: Category) {
        category = item
        jump($tileBump)
    }

    /// A quick little jump: on, then back off a moment later (the springs make it bounce).
    private func jump(_ flag: Binding<Bool>) {
        withAnimation(Motion.press) { flag.wrappedValue = true }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 160_000_000)
            withAnimation(Motion.press) { flag.wrappedValue = false }
        }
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
            isTrial = existing.isTrial
            trialEndsAtEnd = existing.isTrial ? existing.trialEndsAtEnd : true
            if let end = existing.trialEndDate {
                trialEnd = end
            }
            reminderEnabled = existing.reminderEnabled
            reminderDays = existing.reminderDaysBefore
            notes = existing.notes
            if let limit = existing.paymentLimit {
                limited = true
                paymentCount = max(1, limit)
            }
            if existing.cycleEvery == 1 && existing.cycleUnit == .month {
                choice = .monthly
            } else if existing.cycleEvery == 1 && existing.cycleUnit == .year {
                choice = .yearly
            } else {
                choice = .custom
                customEvery = existing.cycleEvery
                customUnit = existing.cycleUnit
            }
            let calendar = Calendar.current
            if calendar.isDateInToday(firstDate) {
                whenChoice = .today
            } else if calendar.isDateInTomorrow(firstDate) {
                whenChoice = .tomorrow
            } else {
                whenChoice = .custom
            }
            // Open the details by default when something is filled in there.
            showMore = isTrial || !notes.isEmpty
        }
        if category == nil {
            category = categories.first(where: { $0.isFallback })
        }
    }

    private func save() {
        guard let cents = amountCents else { return }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        let target: Subscription
        if let existing = subscription {
            target = existing
        } else {
            target = Subscription(name: trimmed, amountCents: cents)
            modelContext.insert(target)
        }
        target.name = trimmed
        target.amountCents = cents
        target.cycleEvery = cycle.every
        target.cycleUnit = cycle.unit
        // Saved at noon of the chosen day: a time near midnight could slide to the day before or after when the
        // phone is in another time zone, and every renewal would move with it.
        target.firstPaymentDate = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: firstDate) ?? firstDate
        target.category = category ?? categories.first(where: { $0.isFallback })
        target.isTrial = isTrial
        target.trialEndDate = isTrial ? trialEnd : nil
        target.trialEndsAtEnd = isTrial && trialEndsAtEnd
        target.reminderEnabled = reminderEnabled
        target.reminderDaysBefore = reminderDays
        target.notes = notes
        target.paymentLimit = limited ? max(1, paymentCount) : nil
        try? modelContext.save()
        // A changed date, cycle or price changes what is "da confermare"; a new subscription due today shows up now.
        PaymentService.sync(modelContext)
        AppLog.info(isEditing ? "Abbonamento modificato" : "Abbonamento aggiunto")
        Haptics.success()

        if isEditing || Motion.reduced {
            dismiss()
        } else {
            // Let the confetti fly, then close.
            withAnimation(Motion.bounce) { saved = true }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 850_000_000)
                dismiss()
            }
        }
    }

    private func deleteSubscription() {
        guard let existing = subscription else { return }
        modelContext.delete(existing)
        try? modelContext.save()
        AppLog.info("Abbonamento eliminato")
        dismiss()
    }
}

// MARK: - Pieces

/// The list row as it will look, driven by the form.
private struct FormPreviewRow: View {
    let name: String
    let hasName: Bool
    let details: String
    let symbol: String
    let tint: Color
    let ink: Color
    let amountText: String
    let hasAmount: Bool
    let nextText: String
    let tileScale: CGFloat
    let amountScale: CGFloat

    var body: some View {
        HStack(spacing: Space.s2) {
            ZStack {
                // Dashed while there is no name yet, a solid ring once there is.
                Circle()
                    .stroke(Theme.line, style: StrokeStyle(lineWidth: 3, dash: hasName ? [] : [3, 6]))
                Image(systemName: symbol)
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(ink)
                    .frame(width: 48, height: 48)
                    .background(tint.opacity(0.7), in: Circle())
                    .scaleEffect(tileScale)
            }
            .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: Space.s0) {
                Text(name)
                    .serif(17)
                    .foregroundStyle(Theme.ink)
                    .opacity(hasName ? 1 : 0.45)
                    .lineLimit(1)
                Text(details)
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
                    .lineLimit(1)
            }

            Spacer(minLength: Space.s1)

            VStack(alignment: .trailing, spacing: Space.s0) {
                Text(amountText)
                    .serif(17)
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .opacity(hasAmount ? 1 : 0.45)
                    .scaleEffect(amountScale, anchor: .trailing)
                    .lineLimit(1)
                Text(nextText)
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
            }
        }
        .padding(.vertical, Space.s2)
        .overlay(alignment: .top) { Hairline() }
        .overlay(alignment: .bottom) { Hairline() }
        .animation(Motion.press, value: tint)
    }
}

/// Pill-shaped choice: accent when chosen, springs when pressed.
private struct PillButton: View {
    let title: String
    let selected: Bool
    let action: () -> Void
    @Environment(\.appAccent) private var accent

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Text(title)
                .font(AppFont.sans(15, selected ? .semibold : .regular))
                .foregroundStyle(selected ? Theme.btnFg : Theme.ink)
                .padding(.horizontal, Space.s2)
                .frame(height: 44)
                .background(selected ? accent.color : Theme.tag, in: Capsule())
                .animation(Motion.press, value: selected)
        }
        .buttonStyle(PressStyle())
    }
}

/// Confetti that flies out of the save button, in the category's colours.
private struct ConfettiBurst: View {
    let colors: [Color]
    @State private var go = false

    var body: some View {
        ZStack {
            ForEach(0..<18, id: \.self) { index in
                piece(index)
            }
        }
        .allowsHitTesting(false)
        .onAppear { go = true }
    }

    private func piece(_ index: Int) -> some View {
        let angle = CGFloat(index) / 18 * 2 * .pi
        let radius = CGFloat(90 + (index % 3) * 38)
        let dx = cos(angle) * radius
        let dy = sin(angle) * radius * 0.9 - 30
        return RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(colors[index % colors.count])
            .frame(width: 10, height: 10)
            .rotationEffect(.degrees(go ? 200 : 0))
            .scaleEffect(go ? 1 : 0.3)
            .offset(x: go ? dx : 0, y: go ? dy : 0)
            .opacity(go ? 0 : 1)
            .animation(.easeOut(duration: 0.9).delay(Double(index % 4) * 0.03), value: go)
    }
}
