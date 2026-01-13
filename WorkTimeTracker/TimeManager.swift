import Foundation
import Combine

class TimeManager: ObservableObject {
    // Timer state - single unified timer with optional project tag
    @Published var isRunning = false
    @Published var currentSessionStart: Date?
    @Published var currentProjectId: UUID?  // Optional project for current session
    @Published var todaySessions: [WorkSession] = []
    @Published var allWorkDays: [WorkDay] = []

    var settingsManager: SettingsManager?

    // Undo support
    let undoManager = UndoManager()

    private var timer: Timer?
    private var autoSaveTimer: Timer?
    private let dataStore = DataStore()

    // Track which day we loaded data for (to detect day changes)
    private var loadedForDate: Date?

    // Auto-save interval in seconds (save running session every 2 minutes)
    private let autoSaveInterval: TimeInterval = 120
    
    // MARK: - Computed Properties
    
    var todayTotalSeconds: Int {
        // Check for day change before calculating
        checkForDayChange()

        var total = todaySessions.reduce(0) { $0 + $1.durationSeconds }

        // Add current running session
        if isRunning, let start = currentSessionStart {
            total += Int(Date().timeIntervalSince(start))
        }

        return total
    }

    /// Check if the day has changed since we loaded data
    private func checkForDayChange() {
        let calendar = Calendar.current
        let today = Date()

        guard let loadedDate = loadedForDate else {
            // First access - load data
            loadTodayData()
            return
        }

        if !calendar.isDate(loadedDate, inSameDayAs: today) {
            // Day has changed - reload data for the new day
            loadTodayData()
        }
    }
    
    var weekTotalSeconds: Int {
        let calendar = Calendar.current
        let today = Date()
        let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: today))!

        var total = 0

        for workDay in allWorkDays {
            // Skip today - we'll use todayTotalSeconds instead to include running session
            if calendar.isDate(workDay.date, inSameDayAs: today) {
                continue
            }
            if workDay.date >= weekStart && workDay.date < today {
                total += workDay.totalSeconds
            }
        }

        // Add today's current total (includes running session if any)
        total += todayTotalSeconds

        return total
    }
    
    // MARK: - Timer Controls

    /// Start the timer with an optional project tag
    func start(projectId: UUID? = nil) {
        guard !isRunning else { return }

        isRunning = true
        currentSessionStart = Date()
        currentProjectId = projectId ?? settingsManager?.defaultProject?.id

        // Start update timer
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.objectWillChange.send()
        }

        // Start auto-save timer to prevent data loss on crash/kill
        autoSaveTimer = Timer.scheduledTimer(withTimeInterval: autoSaveInterval, repeats: true) { [weak self] _ in
            self?.autoSaveRunningSession()
        }
    }

    /// Auto-save the current running session (creates a checkpoint)
    private func autoSaveRunningSession() {
        guard isRunning, let start = currentSessionStart else { return }

        // Temporarily save the running session
        let tempSession = WorkSession(startTime: start, endTime: Date(), projectId: currentProjectId)

        // Find or create today's entry and update it
        let calendar = Calendar.current
        let today = Date()
        let todayStart = calendar.startOfDay(for: today)

        // Create a copy of sessions including the running one
        var sessionsToSave = todaySessions
        sessionsToSave.append(tempSession)

        // Save to disk
        if let index = allWorkDays.firstIndex(where: {
            calendar.isDate(calendar.startOfDay(for: $0.date), inSameDayAs: todayStart)
        }) {
            var updatedDay = allWorkDays[index]
            updatedDay.sessions = sessionsToSave
            var updatedDays = allWorkDays
            updatedDays[index] = updatedDay
            dataStore.saveWorkDays(updatedDays)
        } else {
            var updatedDays = allWorkDays
            let newDay = WorkDay(date: todayStart, sessions: sessionsToSave)
            updatedDays.append(newDay)
            dataStore.saveWorkDays(updatedDays)
        }
    }

    func pause() {
        guard isRunning, let start = currentSessionStart else { return }

        isRunning = false
        timer?.invalidate()
        timer = nil
        autoSaveTimer?.invalidate()
        autoSaveTimer = nil

        // Save the completed session with optional project
        let session = WorkSession(startTime: start, endTime: Date(), projectId: currentProjectId)
        todaySessions.append(session)
        currentSessionStart = nil
        currentProjectId = nil

        saveData()
    }

    func stopSession() {
        if isRunning {
            pause()
        }
        saveData()
    }

    /// Change the project for the current running session
    func setCurrentProject(_ projectId: UUID?) {
        currentProjectId = projectId
    }

    /// Get total seconds worked on a specific project today
    func projectTotalSeconds(for projectId: UUID) -> Int {
        var total = todaySessions
            .filter { $0.projectId == projectId }
            .reduce(0) { $0 + $1.durationSeconds }

        // Add running session if it's for this project
        if isRunning, currentProjectId == projectId, let start = currentSessionStart {
            total += Int(Date().timeIntervalSince(start))
        }

        return total
    }
    
    // MARK: - Overtime Calculation

    func calculateOvertimeSeconds() -> Int {
        guard let settings = settingsManager else { return 0 }

        let calendar = Calendar.current
        let today = Date()
        let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: today))!

        var workedSeconds = 0
        var expectedSeconds = 0

        // Calculate for each day this week
        var currentDate = weekStart
        while currentDate <= today {
            let isHoliday = HolidayManager.shared.isHoliday(date: currentDate, region: settings.region)
            let isWeekend = calendar.isDateInWeekend(currentDate)
            let workDay = allWorkDays.first(where: { calendar.isDate($0.date, inSameDayAs: currentDate) })

            // Check vacation status
            let vacationType = workDay?.vacationType ?? .none

            if !isHoliday && !isWeekend {
                // Use weekly hours / 5 to get accurate daily expected (e.g., 36h/week = 7.2h/day)
                let dailyExpectedSeconds = Int(settings.expectedDailyHoursFromWeekly * 3600)

                switch vacationType {
                case .none:
                    expectedSeconds += dailyExpectedSeconds
                case .vacation, .sickLeave:
                    // Full vacation/sick day - no expected work
                    break
                case .vacationMorning, .vacationAfternoon, .sickLeaveMorning, .sickLeaveAfternoon:
                    // Half day - half expected work
                    expectedSeconds += dailyExpectedSeconds / 2
                }
            }

            // Add worked time for this day
            if calendar.isDate(currentDate, inSameDayAs: today) {
                workedSeconds += todayTotalSeconds
            } else if let day = workDay {
                workedSeconds += day.totalSeconds
            }

            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
        }

        return workedSeconds - expectedSeconds
    }

    /// Calculate total accumulated overtime across all recorded work days
    func calculateTotalOvertimeSeconds() -> Int {
        guard let settings = settingsManager else { return 0 }

        let calendar = Calendar.current
        let today = Date()

        var workedSeconds = 0
        var expectedSeconds = 0

        // Get all unique dates we have data for
        var processedDates = Set<String>()
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"

        for workDay in allWorkDays {
            let dateKey = dateFormatter.string(from: workDay.date)
            guard !processedDates.contains(dateKey) else { continue }
            processedDates.insert(dateKey)

            // Skip future dates
            guard workDay.date <= today else { continue }

            let isHoliday = HolidayManager.shared.isHoliday(date: workDay.date, region: settings.region)
            let isWeekend = calendar.isDateInWeekend(workDay.date)
            let vacationType = workDay.vacationType

            if !isHoliday && !isWeekend {
                // Use weekly hours / 5 to get accurate daily expected
                let dailyExpectedSeconds = Int(settings.expectedDailyHoursFromWeekly * 3600)

                switch vacationType {
                case .none:
                    expectedSeconds += dailyExpectedSeconds
                case .vacation, .sickLeave:
                    break
                case .vacationMorning, .vacationAfternoon, .sickLeaveMorning, .sickLeaveAfternoon:
                    expectedSeconds += dailyExpectedSeconds / 2
                }
            }

            // Use workDay.totalSeconds which includes all sessions (main + project)
            workedSeconds += workDay.totalSeconds

            // For today, also add any currently running session not yet saved
            if calendar.isDate(workDay.date, inSameDayAs: today) {
                if isRunning, let start = currentSessionStart {
                    workedSeconds += Int(Date().timeIntervalSince(start))
                }
            }
        }

        return workedSeconds - expectedSeconds
    }

    /// Get weekly overtime breakdown for a given month
    func getWeeklyOvertimeBreakdown(for month: Date) -> [WeeklyOvertime] {
        guard let settings = settingsManager else { return [] }

        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month], from: month)
        let startOfMonth = calendar.date(from: components)!
        let endOfMonth = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: startOfMonth)!
        let today = Date()

        var weeks: [WeeklyOvertime] = []
        var currentWeekStart = startOfMonth

        // Adjust to Monday if not already
        let weekday = calendar.component(.weekday, from: currentWeekStart)
        let daysToMonday = (weekday == 1) ? -6 : (2 - weekday)
        if daysToMonday != 0 {
            currentWeekStart = calendar.date(byAdding: .day, value: daysToMonday, to: currentWeekStart)!
        }

        while currentWeekStart <= endOfMonth {
            let weekEnd = calendar.date(byAdding: .day, value: 6, to: currentWeekStart)!
            let effectiveEnd = min(weekEnd, today)

            var workedSeconds = 0
            var expectedSeconds = 0
            var currentDate = currentWeekStart

            while currentDate <= effectiveEnd {
                // Only count days within the month
                let dateMonth = calendar.component(.month, from: currentDate)
                let monthMonth = calendar.component(.month, from: month)

                if dateMonth == monthMonth && currentDate <= today {
                    let isHoliday = HolidayManager.shared.isHoliday(date: currentDate, region: settings.region)
                    let isWeekend = calendar.isDateInWeekend(currentDate)
                    let workDay = allWorkDays.first(where: { calendar.isDate($0.date, inSameDayAs: currentDate) })
                    let vacationType = workDay?.vacationType ?? .none

                    if !isHoliday && !isWeekend {
                        // Use weekly hours / 5 to get accurate daily expected
                        let dailyExpectedSeconds = Int(settings.expectedDailyHoursFromWeekly * 3600)

                        switch vacationType {
                        case .none:
                            expectedSeconds += dailyExpectedSeconds
                        case .vacation, .sickLeave:
                            break
                        case .vacationMorning, .vacationAfternoon, .sickLeaveMorning, .sickLeaveAfternoon:
                            expectedSeconds += dailyExpectedSeconds / 2
                        }
                    }

                    // Use workDay.totalSeconds which includes all sessions (main + project)
                    if let day = workDay {
                        workedSeconds += day.totalSeconds
                    }

                    // For today, also add any currently running session not yet saved
                    if calendar.isDate(currentDate, inSameDayAs: today) {
                        if isRunning, let start = currentSessionStart {
                            workedSeconds += Int(Date().timeIntervalSince(start))
                        }
                    }
                }

                currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
            }

            let weekNumber = calendar.component(.weekOfYear, from: currentWeekStart)
            weeks.append(WeeklyOvertime(
                weekNumber: weekNumber,
                weekStart: currentWeekStart,
                weekEnd: weekEnd,
                workedSeconds: workedSeconds,
                expectedSeconds: expectedSeconds
            ))

            currentWeekStart = calendar.date(byAdding: .day, value: 7, to: currentWeekStart)!
        }

        return weeks
    }
    
    // MARK: - Data Persistence

    func loadTodayData() {
        allWorkDays = dataStore.loadWorkDays()

        let calendar = Calendar.current
        let today = Date()
        let todayStart = calendar.startOfDay(for: today)

        // Track which day we loaded for (to detect day changes)
        loadedForDate = todayStart

        // Find today's entry using startOfDay for both dates to avoid timezone issues
        if let todayWorkDay = allWorkDays.first(where: {
            calendar.isDate(calendar.startOfDay(for: $0.date), inSameDayAs: todayStart)
        }) {
            todaySessions = todayWorkDay.sessions
        } else {
            todaySessions = []
        }
    }

    func saveData() {
        let calendar = Calendar.current
        let today = Date()
        let todayStart = calendar.startOfDay(for: today)

        // Update or create today's work day
        if let index = allWorkDays.firstIndex(where: {
            calendar.isDate(calendar.startOfDay(for: $0.date), inSameDayAs: todayStart)
        }) {
            allWorkDays[index].sessions = todaySessions
        } else {
            // Use normalized date (start of day) for new entries
            let newWorkDay = WorkDay(date: todayStart, sessions: todaySessions)
            allWorkDays.append(newWorkDay)
        }

        dataStore.saveWorkDays(allWorkDays)
    }

    // MARK: - Vacation Management

    func setVacation(for date: Date, type: VacationType) {
        let calendar = Calendar.current
        let dateStart = calendar.startOfDay(for: date)

        if let index = allWorkDays.firstIndex(where: {
            calendar.isDate(calendar.startOfDay(for: $0.date), inSameDayAs: dateStart)
        }) {
            allWorkDays[index].vacationType = type
        } else {
            // Use normalized date for new entries
            let newWorkDay = WorkDay(date: dateStart, vacationType: type)
            allWorkDays.append(newWorkDay)
        }

        dataStore.saveWorkDays(allWorkDays)
    }

    func getVacationType(for date: Date) -> VacationType {
        let calendar = Calendar.current
        let dateStart = calendar.startOfDay(for: date)
        return allWorkDays.first(where: {
            calendar.isDate(calendar.startOfDay(for: $0.date), inSameDayAs: dateStart)
        })?.vacationType ?? .none
    }

    func getVacationDaysUsed(in year: Int) -> (full: Int, half: Int) {
        let calendar = Calendar.current
        var fullDays = 0
        var halfDays = 0

        for workDay in allWorkDays {
            let dayYear = calendar.component(.year, from: workDay.date)
            if dayYear == year {
                switch workDay.vacationType {
                case .vacation:
                    fullDays += 1
                case .vacationMorning, .vacationAfternoon:
                    halfDays += 1
                case .none, .sickLeave, .sickLeaveMorning, .sickLeaveAfternoon:
                    // Sick days don't count as vacation days used
                    break
                }
            }
        }

        return (fullDays, halfDays)
    }

    // MARK: - Undo Support

    /// Update sessions for a date with undo support
    func updateSessions(for date: Date, newSessions: [WorkSession], actionName: String = "Session Change") {
        let calendar = Calendar.current
        let dateStart = calendar.startOfDay(for: date)
        let isToday = calendar.isDateInToday(date)

        // Capture old state for undo
        let oldSessions: [WorkSession]
        let hadWorkDay: Bool

        if isToday {
            oldSessions = todaySessions
            hadWorkDay = true
        } else if let workDay = allWorkDays.first(where: {
            calendar.isDate(calendar.startOfDay(for: $0.date), inSameDayAs: dateStart)
        }) {
            oldSessions = workDay.sessions
            hadWorkDay = true
        } else {
            oldSessions = []
            hadWorkDay = false
        }

        // Register undo action
        undoManager.registerUndo(withTarget: self) { [weak self] target in
            if hadWorkDay || !oldSessions.isEmpty {
                self?.updateSessions(for: date, newSessions: oldSessions, actionName: actionName)
            } else {
                // Remove the work day if it didn't exist before
                self?.removeWorkDay(for: date)
            }
        }
        undoManager.setActionName(actionName)

        // Apply the change
        if isToday {
            todaySessions = newSessions
            saveData()
        } else {
            if let index = allWorkDays.firstIndex(where: {
                calendar.isDate(calendar.startOfDay(for: $0.date), inSameDayAs: dateStart)
            }) {
                allWorkDays[index].sessions = newSessions
            } else {
                // Use normalized date for new entries
                let newDay = WorkDay(date: dateStart, sessions: newSessions)
                allWorkDays.append(newDay)
            }
            dataStore.saveWorkDays(allWorkDays)
        }

        objectWillChange.send()
    }

    /// Set vacation type with undo support
    func setVacationWithUndo(for date: Date, type: VacationType, actionName: String = "Absence Change") {
        let oldType = getVacationType(for: date)

        // Register undo action
        undoManager.registerUndo(withTarget: self) { [weak self] _ in
            self?.setVacationWithUndo(for: date, type: oldType, actionName: actionName)
        }
        undoManager.setActionName(actionName)

        // Apply the change
        setVacation(for: date, type: type)
    }

    /// Remove a work day entry
    private func removeWorkDay(for date: Date) {
        let calendar = Calendar.current
        let dateStart = calendar.startOfDay(for: date)
        allWorkDays.removeAll {
            calendar.isDate(calendar.startOfDay(for: $0.date), inSameDayAs: dateStart)
        }
        dataStore.saveWorkDays(allWorkDays)
        objectWillChange.send()
    }

    /// Check if undo is available
    var canUndo: Bool {
        undoManager.canUndo
    }

    /// Check if redo is available
    var canRedo: Bool {
        undoManager.canRedo
    }

    /// Perform undo
    func undo() {
        if undoManager.canUndo {
            undoManager.undo()
        }
    }

    /// Perform redo
    func redo() {
        if undoManager.canRedo {
            undoManager.redo()
        }
    }

    // MARK: - Statistics

    func getMonthlyStats(for month: Date) -> MonthlyStats {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month], from: month)
        let startOfMonth = calendar.date(from: components)!
        let endOfMonth = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: startOfMonth)!

        var totalWorked = 0
        var totalExpected = 0
        var workDaysCount = 0
        var vacationDays = 0
        var halfVacationDays = 0

        var currentDate = startOfMonth
        while currentDate <= endOfMonth {
            let isHoliday = HolidayManager.shared.isHoliday(date: currentDate, region: settingsManager?.region ?? "DE-BY")
            let isWeekend = calendar.isDateInWeekend(currentDate)
            let workDay = allWorkDays.first(where: { calendar.isDate($0.date, inSameDayAs: currentDate) })
            let vacationType = workDay?.vacationType ?? .none

            if !isHoliday && !isWeekend {
                // Use weekly hours / 5 to get accurate daily expected (default 40h/week = 8h/day)
                let dailyExpectedSeconds = Int((settingsManager?.expectedDailyHoursFromWeekly ?? 8.0) * 3600)

                switch vacationType {
                case .none:
                    totalExpected += dailyExpectedSeconds
                    workDaysCount += 1
                case .vacation:
                    vacationDays += 1
                case .vacationMorning, .vacationAfternoon:
                    totalExpected += dailyExpectedSeconds / 2
                    halfVacationDays += 1
                    workDaysCount += 1
                case .sickLeave:
                    // Sick leave - no expected work, doesn't count as vacation
                    break
                case .sickLeaveMorning, .sickLeaveAfternoon:
                    // Half sick day - half expected work
                    totalExpected += dailyExpectedSeconds / 2
                    workDaysCount += 1
                }
            }

            if let day = workDay {
                totalWorked += day.totalSeconds
            }

            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
        }

        return MonthlyStats(
            month: month,
            totalWorkedSeconds: totalWorked,
            totalExpectedSeconds: totalExpected,
            workDays: workDaysCount,
            vacationDays: vacationDays,
            halfVacationDays: halfVacationDays
        )
    }

    func getProjectStats(for month: Date) -> [ProjectStats] {
        guard let settings = settingsManager else { return [] }

        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month], from: month)
        let startOfMonth = calendar.date(from: components)!
        let endOfMonth = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: startOfMonth)!

        var projectTotals: [UUID: (seconds: Int, count: Int)] = [:]

        for workDay in allWorkDays {
            if workDay.date >= startOfMonth && workDay.date <= endOfMonth {
                for session in workDay.sessions where session.projectId != nil {
                    let projectId = session.projectId!
                    var current = projectTotals[projectId] ?? (0, 0)
                    current.seconds += session.durationSeconds
                    current.count += 1
                    projectTotals[projectId] = current
                }
            }
        }

        return settings.projects.compactMap { project in
            guard let totals = projectTotals[project.id] else { return nil }
            return ProjectStats(project: project, totalSeconds: totals.seconds, sessionCount: totals.count)
        }
    }
}

// MARK: - Data Store

class DataStore {
    private let fileManager = FileManager.default
    
    private var dataDirectory: URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let appDir = appSupport.appendingPathComponent("WorkTimeTracker", isDirectory: true)
        
        if !fileManager.fileExists(atPath: appDir.path) {
            try? fileManager.createDirectory(at: appDir, withIntermediateDirectories: true)
        }
        
        return appDir
    }
    
    private var workDaysFile: URL {
        return dataDirectory.appendingPathComponent("workdays.json")
    }
    
    func loadWorkDays() -> [WorkDay] {
        guard fileManager.fileExists(atPath: workDaysFile.path) else {
            return []
        }
        
        do {
            let data = try Data(contentsOf: workDaysFile)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode([WorkDay].self, from: data)
        } catch {
            print("Error loading work days: \(error)")
            return []
        }
    }
    
    func saveWorkDays(_ workDays: [WorkDay]) {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = .prettyPrinted
            let data = try encoder.encode(workDays)
            try data.write(to: workDaysFile)
        } catch {
            print("Error saving work days: \(error)")
        }
    }
}
