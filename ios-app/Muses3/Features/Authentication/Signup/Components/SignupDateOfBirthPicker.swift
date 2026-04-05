import SwiftUI // Needed because this file defines a custom SwiftUI date-of-birth picker component.

/// Custom date-of-birth picker that shows only valid selectable values for month/day/year.
///
/// Why this exists:
/// - Native wheel DatePicker still shows out-of-range rows as disabled/gray,
/// - signup wants social-app-style wheels where invalid years are never displayed,
/// - keeping month/day/year explicit makes the selectable range deterministic.
struct SignupDateOfBirthPicker: View {

    @Environment(\.theme) private var theme

    @Binding var date: Date // Bound value keeps parent screen state as the single source of truth.

    let minimumYear: Int // Earliest selectable year shown in the year wheel.
    let maximumYear: Int // Latest selectable year shown in the year wheel.

    @State private var selectedYear: Int = 2000 // Local wheel state mirrors the bound date.
    @State private var selectedMonth: Int = 1 // Local wheel state mirrors the bound date.
    @State private var selectedDay: Int = 1 // Local wheel state mirrors the bound date.

    private let calendar = Calendar(identifier: .gregorian) // Stable Gregorian calendar keeps date math predictable.
    private let shortMonthSymbols = DateFormatter().thenShortMonthSymbols() // Precomputed month labels avoid per-row formatter allocation churn.

    var body: some View {
        HStack(spacing: 0) {
            wheelPicker(title: "Month", selection: $selectedMonth, values: Array(1...12), label: monthLabel)
            wheelPicker(title: "Day", selection: $selectedDay, values: availableDays, label: dayLabel)
            wheelPicker(title: "Year", selection: $selectedYear, values: Array(minimumYear...maximumYear), label: yearLabel)
        }
        .frame(maxWidth: .infinity)
        .onAppear {
            synchronizeFromBoundDate(date)
        }
        .onChange(of: selectedYear) { _, _ in
            normalizeAndCommitSelection()
        }
        .onChange(of: selectedMonth) { _, _ in
            normalizeAndCommitSelection()
        }
        .onChange(of: selectedDay) { _, _ in
            normalizeAndCommitSelection()
        }
        .onChange(of: date) { _, newDate in
            synchronizeFromBoundDate(newDate)
        }
    }

    private var availableDays: [Int] { // Derive valid day values from selected month/year so impossible days never appear.
        let safeYear = min(max(selectedYear, minimumYear), maximumYear)
        let safeMonth = min(max(selectedMonth, 1), 12)

        let components = DateComponents(year: safeYear, month: safeMonth)
        guard let referenceDate = calendar.date(from: components), let dayRange = calendar.range(of: .day, in: .month, for: referenceDate) else {
            return Array(1...31)
        }

        return Array(dayRange)
    }

    private func normalizeAndCommitSelection() {
        let safeYear = min(max(selectedYear, minimumYear), maximumYear)
        let safeMonth = min(max(selectedMonth, 1), 12)
        let safeDay = min(max(selectedDay, 1), availableDays.count)

        if selectedYear != safeYear { selectedYear = safeYear }
        if selectedMonth != safeMonth { selectedMonth = safeMonth }
        if selectedDay != safeDay { selectedDay = safeDay }

        let components = DateComponents(year: safeYear, month: safeMonth, day: safeDay)
        guard let resolvedDate = calendar.date(from: components) else { return }

        if calendar.isDate(resolvedDate, inSameDayAs: date) == false {
            date = resolvedDate
        }
    }

    private func synchronizeFromBoundDate(_ sourceDate: Date) {
        let components = calendar.dateComponents([.year, .month, .day], from: sourceDate)

        guard let incomingYear = components.year, let incomingMonth = components.month, let incomingDay = components.day else {
            return
        }

        let clampedYear = min(max(incomingYear, minimumYear), maximumYear)
        let clampedMonth = min(max(incomingMonth, 1), 12)

        let monthComponents = DateComponents(year: clampedYear, month: clampedMonth)
        let monthDate = calendar.date(from: monthComponents)
        let maxValidDay = monthDate.flatMap { calendar.range(of: .day, in: .month, for: $0)?.count } ?? 31
        let clampedDay = min(max(incomingDay, 1), maxValidDay)

        if selectedYear != clampedYear { selectedYear = clampedYear }
        if selectedMonth != clampedMonth { selectedMonth = clampedMonth }
        if selectedDay != clampedDay { selectedDay = clampedDay }

        if clampedYear != incomingYear || clampedMonth != incomingMonth || clampedDay != incomingDay {
            let correctedComponents = DateComponents(year: clampedYear, month: clampedMonth, day: clampedDay)
            if let correctedDate = calendar.date(from: correctedComponents), calendar.isDate(correctedDate, inSameDayAs: date) == false {
                date = correctedDate
            }
        }
    }

    @ViewBuilder
    private func wheelPicker(
        title: String,
        selection: Binding<Int>,
        values: [Int],
        label: @escaping (Int) -> String
    ) -> some View {
        VStack(spacing: 8) {
            Text(title)
                .font(theme.typography.micro)
                .foregroundStyle(theme.colors.textSecondary)

            Picker(title, selection: selection) {
                ForEach(values, id: \.self) { value in
                    Text(label(value))
                        .foregroundStyle(theme.colors.textPrimary)
                        .tag(value)
                }
            }
            .labelsHidden()
            .pickerStyle(.wheel)
        }
        .frame(maxWidth: .infinity)
    }

    private func monthLabel(_ month: Int) -> String {
        shortMonthSymbols[month - 1]
    }

    private func dayLabel(_ day: Int) -> String {
        "\(day)"
    }

    private func yearLabel(_ year: Int) -> String {
        "\(year)"
    }
}

private extension DateFormatter {
    func thenShortMonthSymbols() -> [String] {
        locale = Locale(identifier: "en_US_POSIX")
        return shortMonthSymbols
    }
}
