import SwiftUI

struct VacationView: View {
    @EnvironmentObject var timeManager: TimeManager
    @EnvironmentObject var settingsManager: SettingsManager
    @State private var selectedMonth = Date()
    @State private var selectedDate: Date?
    @State private var rangeStart: Date?
    @State private var rangeEnd: Date?

    var body: some View {
        VStack(spacing: 0) {
            // Header with vacation summary
            HStack {
                VStack(alignment: .leading) {
                    Text("Absence \(currentYear)")
                        .font(.headline)

                    let used = timeManager.getVacationDaysUsed(in: currentYear)
                    let totalUsed = Double(used.full) + Double(used.half) * 0.5
                    let remaining = Double(settingsManager.annualVacationDays) - totalUsed

                    Text("Vacation: \(formatVacationDays(totalUsed)) of \(settingsManager.annualVacationDays) days")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    Text("Remaining: \(formatVacationDays(remaining)) days")
                        .font(.subheadline)
                        .foregroundColor(remaining >= 0 ? .green : .red)
                }

                Spacer()

                // Undo/Redo buttons
                HStack(spacing: 4) {
                    Button(action: { timeManager.undo() }) {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    .buttonStyle(.plain)
                    .disabled(!timeManager.canUndo)
                    .help("Undo (⌘Z)")

                    Button(action: { timeManager.redo() }) {
                        Image(systemName: "arrow.uturn.forward")
                    }
                    .buttonStyle(.plain)
                    .disabled(!timeManager.canRedo)
                    .help("Redo (⇧⌘Z)")
                }

                // Help text for range selection
                if rangeStart == nil {
                    Text("Shift+click to select range")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding()

            Divider()

            // Month navigation
            HStack {
                Button(action: previousMonth) {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.plain)

                Spacer()

                Text(monthYearString)
                    .font(.headline)

                Spacer()

                Button(action: nextMonth) {
                    Image(systemName: "chevron.right")
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)

            // Calendar grid
            CalendarGrid(
                month: selectedMonth,
                timeManager: timeManager,
                settingsManager: settingsManager,
                selectedDate: $selectedDate,
                rangeStart: $rangeStart,
                rangeEnd: $rangeEnd
            )
            .padding(.horizontal)

            Spacer(minLength: 8)

            Divider()

            // Legend
            HStack(spacing: 12) {
                LegendItem(color: .blue, label: "Vacation")
                LegendItem(color: .red, label: "Sick")
                LegendItem(color: .orange, label: "Holiday")
                LegendItem(color: .gray.opacity(0.3), label: "Weekend")
            }
            .font(.caption)
            .padding(.vertical, 8)
            .padding(.horizontal)

            // Range selection actions
            if let start = rangeStart, let end = rangeEnd {
                Divider()
                RangeActionView(
                    startDate: start,
                    endDate: end,
                    timeManager: timeManager,
                    settingsManager: settingsManager,
                    onDismiss: { rangeStart = nil; rangeEnd = nil }
                )
                .padding()
            }
            // Single date actions
            else if let date = selectedDate {
                Divider()
                VacationActionView(
                    date: date,
                    timeManager: timeManager,
                    settingsManager: settingsManager,
                    onDismiss: { selectedDate = nil }
                )
                .padding()
            }
        }
        .frame(minWidth: 450, minHeight: 500)
    }

    private var currentYear: Int {
        Calendar.current.component(.year, from: Date())
    }

    private var monthYearString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        formatter.locale = Locale(identifier: "de_DE")
        return formatter.string(from: selectedMonth)
    }

    private func previousMonth() {
        if let newDate = Calendar.current.date(byAdding: .month, value: -1, to: selectedMonth) {
            selectedMonth = newDate
        }
    }

    private func nextMonth() {
        if let newDate = Calendar.current.date(byAdding: .month, value: 1, to: selectedMonth) {
            selectedMonth = newDate
        }
    }

    private func formatVacationDays(_ days: Double) -> String {
        if days == floor(days) {
            return String(format: "%.0f", days)
        } else {
            return String(format: "%.1f", days)
        }
    }
}

struct CalendarGrid: View {
    let month: Date
    let timeManager: TimeManager
    let settingsManager: SettingsManager
    @Binding var selectedDate: Date?
    @Binding var rangeStart: Date?
    @Binding var rangeEnd: Date?

    private let calendar = Calendar.current
    private let weekdaySymbols = ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

    var body: some View {
        VStack(spacing: 4) {
            // Weekday headers
            HStack {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            // Days grid
            let days = daysInMonth
            let firstWeekday = firstWeekdayOfMonth

            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 4) {
                // Empty cells for days before the first of the month
                ForEach(0..<firstWeekday, id: \.self) { _ in
                    Text("")
                        .frame(height: 32)
                }

                // Day cells
                ForEach(days, id: \.self) { date in
                    DayCell(
                        date: date,
                        timeManager: timeManager,
                        settingsManager: settingsManager,
                        isSelected: isDateSelected(date),
                        isInRange: isDateInRange(date)
                    )
                    .onTapGesture {
                        handleTap(on: date, withShift: NSEvent.modifierFlags.contains(.shift))
                    }
                }
            }
        }
    }

    private func isDateSelected(_ date: Date) -> Bool {
        if let selected = selectedDate {
            return calendar.isDate(date, inSameDayAs: selected)
        }
        return false
    }

    private func isDateInRange(_ date: Date) -> Bool {
        guard let start = rangeStart, let end = rangeEnd else { return false }
        let actualStart = min(start, end)
        let actualEnd = max(start, end)
        return date >= actualStart && date <= actualEnd
    }

    private func handleTap(on date: Date, withShift: Bool) {
        if withShift && rangeStart == nil {
            // Start range selection
            rangeStart = date
            rangeEnd = date
            selectedDate = nil
        } else if withShift && rangeStart != nil {
            // Complete range selection
            rangeEnd = date
            selectedDate = nil
        } else {
            // Regular click - single selection
            rangeStart = nil
            rangeEnd = nil
            if calendar.isDate(date, inSameDayAs: selectedDate ?? Date.distantPast) {
                selectedDate = nil
            } else {
                selectedDate = date
            }
        }
    }

    private var daysInMonth: [Date] {
        let components = calendar.dateComponents([.year, .month], from: month)
        let startOfMonth = calendar.date(from: components)!
        let range = calendar.range(of: .day, in: .month, for: startOfMonth)!

        return range.compactMap { day in
            calendar.date(from: DateComponents(year: components.year, month: components.month, day: day))
        }
    }

    private var firstWeekdayOfMonth: Int {
        let components = calendar.dateComponents([.year, .month], from: month)
        let firstDay = calendar.date(from: components)!
        let weekday = calendar.component(.weekday, from: firstDay)
        // Convert to Monday-based (0 = Monday, 6 = Sunday)
        return (weekday + 5) % 7
    }
}

struct DayCell: View {
    let date: Date
    let timeManager: TimeManager
    let settingsManager: SettingsManager
    let isSelected: Bool
    var isInRange: Bool = false

    private let calendar = Calendar.current

    var body: some View {
        ZStack {
            // Range selection background
            if isInRange {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.accentColor.opacity(0.3))
            }

            // Vacation/absence background
            RoundedRectangle(cornerRadius: 4)
                .fill(backgroundColor)

            // Day number
            Text("\(calendar.component(.day, from: date))")
                .font(.system(size: 12))
                .foregroundColor(textColor)
        }
        .frame(height: 32)
        .contentShape(Rectangle())
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .stroke(isSelected || isInRange ? Color.accentColor : Color.clear, lineWidth: isSelected ? 2 : 1)
        )
    }

    private var backgroundColor: Color {
        let vacationType = timeManager.getVacationType(for: date)

        if HolidayManager.shared.isHoliday(date: date, region: settingsManager.region) {
            return .orange.opacity(0.3)
        }

        switch vacationType {
        case .vacation:
            return .blue.opacity(0.6)
        case .vacationMorning, .vacationAfternoon:
            return .blue.opacity(0.3)
        case .sickLeave:
            return .red.opacity(0.6)
        case .sickLeaveMorning, .sickLeaveAfternoon:
            return .red.opacity(0.3)
        case .none:
            if calendar.isDateInWeekend(date) {
                return .gray.opacity(0.2)
            }
            // Light background for weekdays to ensure full cell is tappable
            return .gray.opacity(0.08)
        }
    }

    private var textColor: Color {
        let vacationType = timeManager.getVacationType(for: date)

        if vacationType == .vacation || vacationType == .sickLeave {
            return .white
        }

        if calendar.isDateInToday(date) {
            return .accentColor
        }

        if date > Date() {
            return .secondary
        }

        return .primary
    }
}

struct VacationActionView: View {
    let date: Date
    let timeManager: TimeManager
    let settingsManager: SettingsManager
    let onDismiss: () -> Void

    private let calendar = Calendar.current

    var body: some View {
        VStack(spacing: 12) {
            Text(formatDate(date))
                .font(.headline)

            if isHoliday {
                Text("Public Holiday: \(holidayName)")
                    .foregroundColor(.orange)
            } else if calendar.isDateInWeekend(date) {
                Text("Weekend")
                    .foregroundColor(.secondary)
            } else {
                let currentType = timeManager.getVacationType(for: date)

                VStack(spacing: 8) {
                    // Vacation row
                    HStack(spacing: 8) {
                        Text("Vacation:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .frame(width: 60, alignment: .leading)

                        VacationButton(
                            title: "Full",
                            isActive: currentType == .vacation,
                            color: .blue,
                            action: { setVacation(.vacation) }
                        )

                        VacationButton(
                            title: "AM",
                            isActive: currentType == .vacationMorning,
                            color: .blue,
                            action: { setVacation(.vacationMorning) }
                        )

                        VacationButton(
                            title: "PM",
                            isActive: currentType == .vacationAfternoon,
                            color: .blue,
                            action: { setVacation(.vacationAfternoon) }
                        )
                    }

                    // Sick leave row
                    HStack(spacing: 8) {
                        Text("Sick:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .frame(width: 60, alignment: .leading)

                        VacationButton(
                            title: "Full",
                            isActive: currentType == .sickLeave,
                            color: .red,
                            action: { setVacation(.sickLeave) }
                        )

                        VacationButton(
                            title: "AM",
                            isActive: currentType == .sickLeaveMorning,
                            color: .red,
                            action: { setVacation(.sickLeaveMorning) }
                        )

                        VacationButton(
                            title: "PM",
                            isActive: currentType == .sickLeaveAfternoon,
                            color: .red,
                            action: { setVacation(.sickLeaveAfternoon) }
                        )
                    }

                    // Clear button
                    Button(action: { setVacation(.none) }) {
                        Text("Clear")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .opacity(currentType == .none ? 0.5 : 1)
                }
            }
        }
    }

    private var isHoliday: Bool {
        HolidayManager.shared.isHoliday(date: date, region: settingsManager.region)
    }

    private var holidayName: String {
        let holidays = HolidayManager.shared.getHolidays(
            for: calendar.component(.year, from: date),
            region: settingsManager.region
        )
        return holidays.first(where: { calendar.isDate($0.date, inSameDayAs: date) })?.name ?? ""
    }

    private func setVacation(_ type: VacationType) {
        timeManager.setVacationWithUndo(for: date, type: type, actionName: "Set Absence")
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .full
        formatter.locale = Locale(identifier: "de_DE")
        return formatter.string(from: date)
    }
}

struct RangeActionView: View {
    let startDate: Date
    let endDate: Date
    let timeManager: TimeManager
    let settingsManager: SettingsManager
    let onDismiss: () -> Void

    private let calendar = Calendar.current

    var body: some View {
        VStack(spacing: 12) {
            Text("\(formatDate(min(startDate, endDate))) - \(formatDate(max(startDate, endDate)))")
                .font(.headline)

            Text("\(workingDaysCount) working days selected")
                .font(.subheadline)
                .foregroundColor(.secondary)

            HStack(spacing: 12) {
                Button("Vacation") {
                    setRangeVacation(.vacation)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)

                Button("Sick Leave") {
                    setRangeVacation(.sickLeave)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)

                Button("Clear") {
                    setRangeVacation(.none)
                }
                .buttonStyle(.bordered)
            }

            Button("Cancel") {
                onDismiss()
            }
            .font(.caption)
            .foregroundColor(.secondary)
        }
    }

    private var workingDaysCount: Int {
        let actualStart = min(startDate, endDate)
        let actualEnd = max(startDate, endDate)
        var count = 0
        var currentDate = actualStart

        while currentDate <= actualEnd {
            if !calendar.isDateInWeekend(currentDate) &&
               !HolidayManager.shared.isHoliday(date: currentDate, region: settingsManager.region) {
                count += 1
            }
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
        }
        return count
    }

    private func setRangeVacation(_ type: AbsenceType) {
        let actualStart = min(startDate, endDate)
        let actualEnd = max(startDate, endDate)
        var currentDate = actualStart

        // Group all changes as one undo action
        timeManager.undoManager.beginUndoGrouping()

        while currentDate <= actualEnd {
            // Only set for working days (skip weekends and holidays)
            if !calendar.isDateInWeekend(currentDate) &&
               !HolidayManager.shared.isHoliday(date: currentDate, region: settingsManager.region) {
                timeManager.setVacationWithUndo(for: currentDate, type: type, actionName: "Set Range Absence")
            }
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
        }

        timeManager.undoManager.endUndoGrouping()
        timeManager.undoManager.setActionName("Set Range Absence")
        onDismiss()
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.locale = Locale(identifier: "de_DE")
        return formatter.string(from: date)
    }
}

struct VacationButton: View {
    let title: String
    let isActive: Bool
    var color: Color = .accentColor
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isActive ? color : Color.gray.opacity(0.2))
                .foregroundColor(isActive ? .white : .primary)
                .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }
}

struct LegendItem: View {
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: 12, height: 12)
            Text(label)
        }
    }
}

#Preview {
    VacationView()
        .environmentObject(TimeManager())
        .environmentObject(SettingsManager())
}
