import Foundation
import AppKit

class ExportManager {
    private let timeManager: TimeManager
    private let settingsManager: SettingsManager

    init(timeManager: TimeManager, settingsManager: SettingsManager) {
        self.timeManager = timeManager
        self.settingsManager = settingsManager
    }

    // MARK: - CSV Export

    func exportToCSV(
        startDate: Date,
        endDate: Date,
        projectIds: Set<UUID>?,
        includeSummary: Bool
    ) -> String {
        var csv = "Date,Day,Project,Start,End,Duration,Break,Total Daily,Vacation,Notes\n"

        let calendar = Calendar.current
        var currentDate = startDate

        while currentDate <= endDate {
            let workDay = timeManager.allWorkDays.first { calendar.isDate($0.date, inSameDayAs: currentDate) }

            if let day = workDay {
                let sessions = filterSessions(day.sessions, projectIds: projectIds)
                let dayTotal = day.totalSeconds

                if sessions.isEmpty && day.vacationType == .none {
                    // No sessions for this day, skip or show empty row
                    if !calendar.isDateInWeekend(currentDate) &&
                       !HolidayManager.shared.isHoliday(date: currentDate, region: settingsManager.region) {
                        csv += formatEmptyRow(date: currentDate, vacationType: day.vacationType)
                    }
                } else {
                    // Add rows for each session
                    for (index, session) in sessions.enumerated() {
                        let isFirst = index == 0
                        let isLast = index == sessions.count - 1
                        csv += formatSessionRow(
                            date: currentDate,
                            session: session,
                            showDailyTotal: isLast,
                            dailyTotal: dayTotal,
                            vacationType: isFirst ? day.vacationType : .none,
                            note: isFirst ? day.note : nil
                        )
                    }

                    // If no sessions but has vacation
                    if sessions.isEmpty && day.vacationType != .none {
                        csv += formatEmptyRow(date: currentDate, vacationType: day.vacationType)
                    }
                }
            } else if !calendar.isDateInWeekend(currentDate) &&
                      !HolidayManager.shared.isHoliday(date: currentDate, region: settingsManager.region) {
                // Working day with no data
                csv += formatEmptyRow(date: currentDate, vacationType: .none)
            }

            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
        }

        if includeSummary {
            csv += "\n"
            csv += generateSummary(startDate: startDate, endDate: endDate, projectIds: projectIds)
        }

        return csv
    }

    private func filterSessions(_ sessions: [WorkSession], projectIds: Set<UUID>?) -> [WorkSession] {
        guard let projectIds = projectIds, !projectIds.isEmpty else {
            return sessions
        }

        return sessions.filter { session in
            if let projectId = session.projectId {
                return projectIds.contains(projectId)
            }
            return projectIds.isEmpty // Include sessions without project if no filter
        }
    }

    private func formatSessionRow(
        date: Date,
        session: WorkSession,
        showDailyTotal: Bool,
        dailyTotal: Int,
        vacationType: VacationType,
        note: String?
    ) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "dd.MM.yyyy"

        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "EEEE"
        dayFormatter.locale = Locale(identifier: "de_DE")

        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm"

        let projectName = projectName(for: session.projectId)
        let duration = formatDuration(session.durationSeconds)
        let dailyTotalStr = showDailyTotal ? formatDuration(dailyTotal) : ""
        let vacationStr = formatVacationType(vacationType)
        let noteStr = (note ?? "").replacingOccurrences(of: ",", with: ";")

        return "\(dateFormatter.string(from: date)),\(dayFormatter.string(from: date)),\(projectName),\(timeFormatter.string(from: session.startTime)),\(timeFormatter.string(from: session.endTime)),\(duration),,\(dailyTotalStr),\(vacationStr),\(noteStr)\n"
    }

    private func formatEmptyRow(date: Date, vacationType: VacationType) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "dd.MM.yyyy"

        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "EEEE"
        dayFormatter.locale = Locale(identifier: "de_DE")

        let vacationStr = formatVacationType(vacationType)

        return "\(dateFormatter.string(from: date)),\(dayFormatter.string(from: date)),,,,,,\(vacationStr),\n"
    }

    private func formatVacationType(_ type: VacationType) -> String {
        switch type {
        case .none: return ""
        case .vacation: return "Vacation (Full)"
        case .vacationMorning: return "Vacation (Morning)"
        case .vacationAfternoon: return "Vacation (Afternoon)"
        case .sickLeave: return "Sick Leave (Full)"
        case .sickLeaveMorning: return "Sick Leave (Morning)"
        case .sickLeaveAfternoon: return "Sick Leave (Afternoon)"
        }
    }

    private func projectName(for projectId: UUID?) -> String {
        guard let id = projectId else { return "" }
        return settingsManager.project(for: id)?.name ?? "Unknown"
    }

    private func formatDuration(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        return String(format: "%d:%02d", hours, minutes)
    }

    private func generateSummary(startDate: Date, endDate: Date, projectIds: Set<UUID>?) -> String {
        var summary = "SUMMARY\n"
        summary += "Period,\(formatDateRange(startDate, endDate))\n"

        let calendar = Calendar.current
        var totalWorked = 0
        var totalExpected = 0
        var projectTotals: [UUID: Int] = [:]
        var vacationDays = 0
        var halfVacationDays = 0

        var currentDate = startDate
        while currentDate <= endDate {
            let isWeekend = calendar.isDateInWeekend(currentDate)
            let isHoliday = HolidayManager.shared.isHoliday(date: currentDate, region: settingsManager.region)
            let workDay = timeManager.allWorkDays.first { calendar.isDate($0.date, inSameDayAs: currentDate) }

            let vacationType = workDay?.vacationType ?? .none

            // Calculate expected (use weekly hours / 5 for accuracy)
            let dailyExpectedSeconds = Int(settingsManager.expectedDailyHoursFromWeekly * 3600)

            if !isWeekend && !isHoliday {
                switch vacationType {
                case .none:
                    totalExpected += dailyExpectedSeconds
                case .vacation:
                    vacationDays += 1
                case .vacationMorning, .vacationAfternoon:
                    halfVacationDays += 1
                    totalExpected += dailyExpectedSeconds / 2
                case .sickLeave:
                    // Full sick day - no expected work
                    break
                case .sickLeaveMorning, .sickLeaveAfternoon:
                    // Half sick day - half expected work
                    totalExpected += dailyExpectedSeconds / 2
                }
            }

            // Calculate worked
            if let day = workDay {
                let sessions = filterSessions(day.sessions, projectIds: projectIds)
                for session in sessions {
                    totalWorked += session.durationSeconds
                    if let projectId = session.projectId {
                        projectTotals[projectId, default: 0] += session.durationSeconds
                    }
                }
            }

            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
        }

        summary += "Total Worked,\(formatDuration(totalWorked))\n"
        summary += "Total Expected,\(formatDuration(totalExpected))\n"

        let overtime = totalWorked - totalExpected
        let sign = overtime >= 0 ? "+" : "-"
        summary += "Overtime,\(sign)\(formatDuration(abs(overtime)))\n"

        if vacationDays > 0 || halfVacationDays > 0 {
            let totalVacation = Double(vacationDays) + Double(halfVacationDays) * 0.5
            summary += "Vacation Days,\(totalVacation)\n"
        }

        // Project breakdown
        if !projectTotals.isEmpty {
            summary += "\nPROJECT BREAKDOWN\n"
            for (projectId, seconds) in projectTotals.sorted(by: { $0.value > $1.value }) {
                let name = settingsManager.project(for: projectId)?.name ?? "Unknown"
                summary += "\(name),\(formatDuration(seconds))\n"
            }
        }

        return summary
    }

    private func formatDateRange(_ start: Date, _ end: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd.MM.yyyy"
        return "\(formatter.string(from: start)) - \(formatter.string(from: end))"
    }

    // MARK: - File Export

    func saveCSV(content: String, suggestedName: String) {
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.commaSeparatedText]
        savePanel.nameFieldStringValue = suggestedName
        savePanel.canCreateDirectories = true

        savePanel.begin { result in
            if result == .OK, let url = savePanel.url {
                do {
                    try content.write(to: url, atomically: true, encoding: .utf8)
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                } catch {
                    #if DEBUG
                    print("Error saving CSV: \(error)")
                    #endif
                }
            }
        }
    }

    func generateFilename(startDate: Date, endDate: Date, projectName: String?) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM"

        let dateStr = formatter.string(from: startDate)
        let projectStr = projectName?.replacingOccurrences(of: " ", with: "_") ?? "All"

        return "WorkTime_\(dateStr)_\(projectStr).csv"
    }
}
