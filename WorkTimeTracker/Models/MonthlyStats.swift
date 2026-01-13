import Foundation

struct MonthlyStats {
    let month: Date
    let totalWorkedSeconds: Int
    let totalExpectedSeconds: Int
    let workDays: Int
    let vacationDays: Int
    let halfVacationDays: Int

    init(month: Date, totalWorkedSeconds: Int, totalExpectedSeconds: Int, workDays: Int, vacationDays: Int = 0, halfVacationDays: Int = 0) {
        self.month = month
        self.totalWorkedSeconds = totalWorkedSeconds
        self.totalExpectedSeconds = totalExpectedSeconds
        self.workDays = workDays
        self.vacationDays = vacationDays
        self.halfVacationDays = halfVacationDays
    }

    var overtimeSeconds: Int {
        return totalWorkedSeconds - totalExpectedSeconds
    }
}

struct ProjectStats {
    let project: Project
    let totalSeconds: Int
    let sessionCount: Int
}

struct WeeklyOvertime: Identifiable {
    let weekNumber: Int
    let weekStart: Date
    let weekEnd: Date
    let workedSeconds: Int
    let expectedSeconds: Int

    var id: Int { weekNumber }

    var overtimeSeconds: Int {
        return workedSeconds - expectedSeconds
    }
}
