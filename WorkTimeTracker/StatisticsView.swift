import SwiftUI

enum StatisticsTab: String, CaseIterable {
    case days = "Days"
    case projects = "Projects"
    case overtime = "Overtime"
}

struct StatisticsView: View {
    @EnvironmentObject var timeManager: TimeManager
    @EnvironmentObject var settingsManager: SettingsManager
    @State private var selectedMonth = Date()
    @State private var selectedProjectId: UUID?
    @State private var selectedTab: StatisticsTab = .days
    @State private var editingDate: Date?

    var body: some View {
        VStack(spacing: 0) {
            // Compact header with month nav and key stats
            HStack {
                Button(action: previousMonth) {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.plain)

                Text(monthYearString)
                    .font(.headline)
                    .frame(width: 120)

                Button(action: nextMonth) {
                    Image(systemName: "chevron.right")
                }
                .buttonStyle(.plain)

                Spacer()

                // Month balance inline
                HStack(spacing: 4) {
                    Text("Month:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(formatOvertimeDuration(monthlyStats.overtimeSeconds))
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(monthlyStats.overtimeSeconds >= 0 ? .green : .red)
                }

                // Total overtime inline
                HStack(spacing: 4) {
                    Text("Total:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(formatOvertimeDuration(totalOvertimeSeconds))
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(totalOvertimeSeconds >= 0 ? .green : .red)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 10)

            Divider()

            // This Week - compact with progress bar
            VStack(spacing: 6) {
                HStack {
                    Text("This Week")
                        .font(.subheadline)
                        .fontWeight(.medium)

                    Spacer()

                    Text("\(formatDuration(weekWorkedSeconds)) / \(formatDuration(weekExpectedSeconds)) target")
                        .font(.subheadline)
                        .monospacedDigit()

                    Text(weekRemainingText)
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(weekRemainingSeconds <= 0 ? .green : .primary)
                        .frame(width: 80, alignment: .trailing)
                }

                WeekProgressBar(worked: weekWorkedSeconds, expected: weekExpectedSeconds)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(Color.gray.opacity(0.05))

            // Tab selector
            Picker("View", selection: $selectedTab) {
                ForEach(StatisticsTab.allCases, id: \.self) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)

            Divider()

            switch selectedTab {
            case .days:
                // Project filter integrated in header
                HStack {
                    Picker("Filter", selection: $selectedProjectId) {
                        Text("All Projects").tag(nil as UUID?)
                        ForEach(settingsManager.projects) { project in
                            Text(project.name).tag(project.id as UUID?)
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(width: 150)

                    Spacer()

                    if monthlyStats.vacationDays > 0 || monthlyStats.halfVacationDays > 0 {
                        Label("\(formatVacationDays())d vacation", systemImage: "airplane")
                            .font(.caption)
                            .foregroundColor(.blue)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 4)

                // Daily breakdown with auto-scroll to today
                ScrollViewReader { proxy in
                    List {
                        ForEach(daysInMonth, id: \.self) { date in
                            DayRow(
                                date: date,
                                timeManager: timeManager,
                                settingsManager: settingsManager,
                                filterProjectId: selectedProjectId
                            )
                            .id(date)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if date <= Date() {
                                    editingDate = date
                                }
                            }
                        }
                    }
                    .onAppear {
                        scrollToToday(proxy: proxy)
                    }
                    .onChange(of: selectedMonth) { _ in
                        scrollToToday(proxy: proxy)
                    }
                }

            case .projects:
                ProjectBreakdownView(month: selectedMonth, timeManager: timeManager, settingsManager: settingsManager)

            case .overtime:
                OvertimeSummaryView(month: selectedMonth, timeManager: timeManager, settingsManager: settingsManager)
            }
        }
        .frame(minWidth: 450, minHeight: 350)
        .sheet(item: $editingDate) { date in
            EditDayView(
                date: date,
                timeManager: timeManager,
                settingsManager: settingsManager,
                onDismiss: { editingDate = nil }
            )
        }
    }

    private var monthlyStats: MonthlyStats {
        timeManager.getMonthlyStats(for: selectedMonth)
    }

    private var totalOvertimeSeconds: Int {
        timeManager.calculateTotalOvertimeSeconds()
    }

    private var weekWorkedSeconds: Int {
        timeManager.weekTotalSeconds
    }

    private var weekExpectedSeconds: Int {
        // Start with the user's weekly target
        var expectedSeconds = settingsManager.expectedWeeklyHours * 3600

        // Subtract for holidays and vacation days
        let calendar = Calendar.current
        let today = Date()
        let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: today))!
        let weekEnd = calendar.date(byAdding: .day, value: 6, to: weekStart)!

        var currentDate = weekStart
        // Use weekly hours / 5 for accuracy
        let dailySeconds = Int(settingsManager.expectedDailyHoursFromWeekly * 3600)

        while currentDate <= weekEnd {
            let isWeekend = calendar.isDateInWeekend(currentDate)
            let isHoliday = HolidayManager.shared.isHoliday(date: currentDate, region: settingsManager.region)

            if !isWeekend {
                if isHoliday {
                    // Holiday - subtract a full day
                    expectedSeconds -= dailySeconds
                } else {
                    let vacationType = timeManager.getVacationType(for: currentDate)

                    switch vacationType {
                    case .vacation, .sickLeave:
                        // Full day off - subtract full day
                        expectedSeconds -= dailySeconds
                    case .vacationMorning, .vacationAfternoon, .sickLeaveMorning, .sickLeaveAfternoon:
                        // Half day off - subtract half day
                        expectedSeconds -= dailySeconds / 2
                    case .none:
                        break
                    }
                }
            }

            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
        }

        return max(0, expectedSeconds)
    }

    private var weekRemainingSeconds: Int {
        weekExpectedSeconds - weekWorkedSeconds
    }

    private var weekRemainingText: String {
        if weekRemainingSeconds <= 0 {
            let overtime = -weekRemainingSeconds
            if overtime == 0 {
                return "Done!"
            }
            return "+\(formatDuration(overtime))"
        } else {
            return "\(formatDuration(weekRemainingSeconds)) left"
        }
    }

    private var monthYearString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        formatter.locale = Locale(identifier: "de_DE")
        return formatter.string(from: selectedMonth)
    }

    private var daysInMonth: [Date] {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month], from: selectedMonth)
        let startOfMonth = calendar.date(from: components)!

        let range = calendar.range(of: .day, in: .month, for: startOfMonth)!

        return range.compactMap { day in
            calendar.date(from: DateComponents(year: components.year, month: components.month, day: day))
        }
    }

    private func scrollToToday(proxy: ScrollViewProxy) {
        let calendar = Calendar.current
        let today = Date()

        // Only scroll if viewing current month
        if calendar.isDate(selectedMonth, equalTo: today, toGranularity: .month) {
            // Find today in the list
            if let todayDate = daysInMonth.first(where: { calendar.isDate($0, inSameDayAs: today) }) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    withAnimation {
                        proxy.scrollTo(todayDate, anchor: .center)
                    }
                }
            }
        }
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

    private func formatDuration(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        return "\(hours)h \(minutes)m"
    }

    private func formatOvertimeDuration(_ seconds: Int) -> String {
        let sign = seconds >= 0 ? "+" : ""
        let absSeconds = abs(seconds)
        let hours = absSeconds / 3600
        let minutes = (absSeconds % 3600) / 60
        return "\(sign)\(hours)h \(minutes)m"
    }

    private func formatVacationDays() -> String {
        let total = Double(monthlyStats.vacationDays) + Double(monthlyStats.halfVacationDays) * 0.5
        if total == floor(total) {
            return String(format: "%.0f", total)
        }
        return String(format: "%.1f", total)
    }
}

struct DayRow: View {
    let date: Date
    let timeManager: TimeManager
    let settingsManager: SettingsManager
    var filterProjectId: UUID?

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(dayString)
                    .font(.body)
                Text(dateString)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            if isVacation || isSickLeave {
                AbsenceBadge(type: vacationType)
            } else if isHoliday {
                Text("Holiday")
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.orange.opacity(0.2))
                    .cornerRadius(4)
            } else if isWeekend {
                Text("Weekend")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else if workedSeconds > 0 {
                if let projectId = filterProjectId, let project = settingsManager.project(for: projectId) {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color(hex: project.color) ?? .blue)
                            .frame(width: 6, height: 6)
                        Text(formatDuration(projectSeconds(for: projectId)))
                            .font(.body)
                            .monospacedDigit()
                    }
                } else {
                    Text(formatDuration(workedSeconds))
                        .font(.body)
                        .monospacedDigit()
                }
            } else if date <= Date() {
                Text("-")
                    .foregroundColor(.secondary)
            }
        }
        .opacity(date > Date() ? 0.5 : 1)
    }

    private var dayString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        formatter.locale = Locale(identifier: "de_DE")
        return formatter.string(from: date)
    }

    private var dateString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d. MMMM"
        formatter.locale = Locale(identifier: "de_DE")
        return formatter.string(from: date)
    }

    private var isWeekend: Bool {
        Calendar.current.isDateInWeekend(date)
    }

    private var isHoliday: Bool {
        HolidayManager.shared.isHoliday(date: date, region: settingsManager.region)
    }

    private var isVacation: Bool {
        switch vacationType {
        case .vacation, .vacationMorning, .vacationAfternoon:
            return true
        default:
            return false
        }
    }

    private var isSickLeave: Bool {
        switch vacationType {
        case .sickLeave, .sickLeaveMorning, .sickLeaveAfternoon:
            return true
        default:
            return false
        }
    }

    private var vacationType: VacationType {
        timeManager.getVacationType(for: date)
    }

    private var workedSeconds: Int {
        let calendar = Calendar.current

        if calendar.isDateInToday(date) {
            return timeManager.todayTotalSeconds
        }

        if let workDay = timeManager.allWorkDays.first(where: { calendar.isDate($0.date, inSameDayAs: date) }) {
            return workDay.totalSeconds
        }

        return 0
    }

    private func projectSeconds(for projectId: UUID) -> Int {
        let calendar = Calendar.current

        if calendar.isDateInToday(date) {
            return timeManager.projectTotalSeconds(for: projectId)
        }

        if let workDay = timeManager.allWorkDays.first(where: { calendar.isDate($0.date, inSameDayAs: date) }) {
            return workDay.totalSeconds(for: projectId)
        }

        return 0
    }

    private func formatDuration(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        return String(format: "%dh %02dm", hours, minutes)
    }
}

struct AbsenceBadge: View {
    let type: VacationType

    var body: some View {
        Text(badgeText)
            .font(.caption)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(badgeColor.opacity(0.2))
            .cornerRadius(4)
    }

    private var badgeText: String {
        switch type {
        case .none: return ""
        case .vacation: return "Vacation"
        case .vacationMorning: return "Vacation (AM)"
        case .vacationAfternoon: return "Vacation (PM)"
        case .sickLeave: return "Sick"
        case .sickLeaveMorning: return "Sick (AM)"
        case .sickLeaveAfternoon: return "Sick (PM)"
        }
    }

    private var badgeColor: Color {
        switch type {
        case .sickLeave, .sickLeaveMorning, .sickLeaveAfternoon:
            return .red
        default:
            return .blue
        }
    }
}

struct ProjectBreakdownView: View {
    let month: Date
    let timeManager: TimeManager
    let settingsManager: SettingsManager

    var body: some View {
        let stats = timeManager.getProjectStats(for: month)

        if stats.isEmpty {
            VStack {
                Spacer()
                Text("No project time tracked this month")
                    .foregroundColor(.secondary)
                Spacer()
            }
        } else {
            List {
                ForEach(stats, id: \.project.id) { stat in
                    HStack {
                        Circle()
                            .fill(Color(hex: stat.project.color) ?? .blue)
                            .frame(width: 12, height: 12)

                        Text(stat.project.name)
                            .font(.body)

                        Spacer()

                        VStack(alignment: .trailing) {
                            Text(formatDuration(stat.totalSeconds))
                                .font(.body)
                                .monospacedDigit()
                            Text("\(stat.sessionCount) sessions")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
    }

    private func formatDuration(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        return String(format: "%dh %02dm", hours, minutes)
    }
}

struct OvertimeSummaryView: View {
    let month: Date
    let timeManager: TimeManager
    let settingsManager: SettingsManager

    var body: some View {
        VStack(spacing: 0) {
            // Total overtime card
            VStack(spacing: 8) {
                Text("Total Overtime")
                    .font(.headline)
                    .foregroundColor(.secondary)

                Text(formatOvertimeDuration(totalOvertime))
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundColor(totalOvertime >= 0 ? .green : .red)

                Text("Accumulated across all tracked days")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(totalOvertime >= 0 ? Color.green.opacity(0.1) : Color.red.opacity(0.1))

            Divider()

            // Weekly breakdown header
            HStack {
                Text("Weekly Breakdown")
                    .font(.headline)
                Spacer()
            }
            .padding(.horizontal)
            .padding(.top, 12)
            .padding(.bottom, 4)

            // Weekly breakdown list
            List {
                ForEach(weeklyOvertime) { week in
                    WeeklyOvertimeRow(week: week)
                }
            }
        }
    }

    private var totalOvertime: Int {
        timeManager.calculateTotalOvertimeSeconds()
    }

    private var weeklyOvertime: [WeeklyOvertime] {
        timeManager.getWeeklyOvertimeBreakdown(for: month)
    }

    private func formatOvertimeDuration(_ seconds: Int) -> String {
        let sign = seconds >= 0 ? "+" : ""
        let absSeconds = abs(seconds)
        let hours = absSeconds / 3600
        let minutes = (absSeconds % 3600) / 60
        return "\(sign)\(hours)h \(minutes)m"
    }
}

struct WeeklyOvertimeRow: View {
    let week: WeeklyOvertime

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Week \(week.weekNumber)")
                    .font(.body)
                    .fontWeight(.medium)
                Text(dateRangeString)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(formatOvertimeDuration(week.overtimeSeconds))
                    .font(.body)
                    .fontWeight(.semibold)
                    .foregroundColor(week.overtimeSeconds >= 0 ? .green : .red)
                    .monospacedDigit()

                Text("\(formatDuration(week.workedSeconds)) / \(formatDuration(week.expectedSeconds))")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .monospacedDigit()
            }
        }
        .padding(.vertical, 4)
    }

    private var dateRangeString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d. MMM"
        formatter.locale = Locale(identifier: "de_DE")
        return "\(formatter.string(from: week.weekStart)) - \(formatter.string(from: week.weekEnd))"
    }

    private func formatDuration(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        return "\(hours)h \(minutes)m"
    }

    private func formatOvertimeDuration(_ seconds: Int) -> String {
        let sign = seconds >= 0 ? "+" : ""
        let absSeconds = abs(seconds)
        let hours = absSeconds / 3600
        let minutes = (absSeconds % 3600) / 60
        return "\(sign)\(hours)h \(minutes)m"
    }
}

// MARK: - Progress Bar

struct WeekProgressBar: View {
    let worked: Int
    let expected: Int

    private var progress: Double {
        guard expected > 0 else { return 0 }
        return Double(worked) / Double(expected)
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Background
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.gray.opacity(0.2))

                // Progress fill
                RoundedRectangle(cornerRadius: 4)
                    .fill(progressColor)
                    .frame(width: min(geometry.size.width * progress, geometry.size.width))

                // 100% marker
                if progress < 1.0 {
                    Rectangle()
                        .fill(Color.secondary.opacity(0.5))
                        .frame(width: 1)
                        .offset(x: geometry.size.width - 1)
                }
            }
        }
        .frame(height: 8)
    }

    private var progressColor: Color {
        if progress >= 1.0 {
            return .green
        } else if progress >= 0.75 {
            return .blue
        } else if progress >= 0.5 {
            return .orange
        } else {
            return .red.opacity(0.7)
        }
    }
}

// MARK: - Date Extension for Identifiable

extension Date: @retroactive Identifiable {
    public var id: TimeInterval { timeIntervalSince1970 }
}

#Preview {
    StatisticsView()
        .environmentObject(TimeManager())
        .environmentObject(SettingsManager())
}
