import SwiftUI

struct MonthYearPickerSheet: View {
    let initialYear: Int
    let initialMonth: Int
    let localization: LocalizationService
    let onApply: (Int, Int) -> Void

    @State private var selectedYear: Int
    @State private var selectedMonth: Int
    @Environment(\.dismiss) private var dismiss

    private let yearRange: [Int]

    init(
        initialYear: Int,
        initialMonth: Int,
        localization: LocalizationService,
        onApply: @escaping (Int, Int) -> Void
    ) {
        self.initialYear = initialYear
        self.initialMonth = initialMonth
        self.localization = localization
        self.onApply = onApply
        self._selectedYear = State(initialValue: initialYear)
        self._selectedMonth = State(initialValue: initialMonth)
        self.yearRange = Array((initialYear - 10)...(initialYear + 5))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: DailySpacing.md) {
                HStack(spacing: 0) {
                    Picker(localization.string("calendar.month_label"), selection: $selectedMonth) {
                        ForEach(1...12, id: \.self) { month in
                            Text(monthLabel(month)).tag(month)
                        }
                    }
                    .pickerStyle(.wheel)

                    Picker(localization.string("calendar.year_label"), selection: $selectedYear) {
                        ForEach(yearRange, id: \.self) { year in
                            Text(String(year)).tag(year)
                        }
                    }
                    .pickerStyle(.wheel)
                }
                .padding(.horizontal)

                PrimaryActionButton(
                    title: localization.string("calendar.apply"),
                    action: {
                        onApply(selectedYear, selectedMonth)
                        dismiss()
                    }
                )
                .padding(.horizontal, DailySpacing.screenHorizontal)
                .padding(.bottom, DailySpacing.md)
            }
            .navigationTitle(localization.string("calendar.picker_title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(localization.string("msg.delete_note_cancel")) {
                        dismiss()
                    }
                    .foregroundStyle(DailyColors.textSecondary)
                }
            }
        }
        .presentationDetents([.height(340)])
    }

    private func monthLabel(_ month: Int) -> String {
        switch localization.language {
        case .vi:
            return "Tháng \(month)"
        case .en:
            let symbols = DateFormatter().monthSymbols ?? []
            return symbols.indices.contains(month - 1) ? symbols[month - 1] : "\(month)"
        }
    }
}
