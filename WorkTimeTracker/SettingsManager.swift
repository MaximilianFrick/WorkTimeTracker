import Foundation
import Combine
import ServiceManagement

class SettingsManager: ObservableObject {
    @Published var expectedDailyHours: Int {
        didSet { UserDefaults.standard.set(expectedDailyHours, forKey: "expectedDailyHours") }
    }

    @Published var expectedWeeklyHours: Int {
        didSet { UserDefaults.standard.set(expectedWeeklyHours, forKey: "expectedWeeklyHours") }
    }

    @Published var region: String {
        didSet { UserDefaults.standard.set(region, forKey: "region") }
    }

    @Published var workStartHour: Int {
        didSet { UserDefaults.standard.set(workStartHour, forKey: "workStartHour") }
    }

    @Published var workEndHour: Int {
        didSet { UserDefaults.standard.set(workEndHour, forKey: "workEndHour") }
    }

    @Published var showOvertimeReminder: Bool {
        didSet { UserDefaults.standard.set(showOvertimeReminder, forKey: "showOvertimeReminder") }
    }

    @Published var launchAtLogin: Bool {
        didSet {
            UserDefaults.standard.set(launchAtLogin, forKey: "launchAtLogin")
            updateLaunchAtLogin()
        }
    }

    // Project settings
    @Published var projects: [Project] {
        didSet { saveProjects() }
    }

    @Published var currentProjectId: UUID? {
        didSet {
            if let id = currentProjectId {
                UserDefaults.standard.set(id.uuidString, forKey: "currentProjectId")
            } else {
                UserDefaults.standard.removeObject(forKey: "currentProjectId")
            }
        }
    }

    // Vacation settings
    @Published var annualVacationDays: Int {
        didSet { UserDefaults.standard.set(annualVacationDays, forKey: "annualVacationDays") }
    }

    init() {
        // Load defaults or use default values
        self.expectedDailyHours = UserDefaults.standard.object(forKey: "expectedDailyHours") as? Int ?? 8
        self.expectedWeeklyHours = UserDefaults.standard.object(forKey: "expectedWeeklyHours") as? Int ?? 40
        self.region = UserDefaults.standard.string(forKey: "region") ?? "DE-BY" // Bavaria default
        self.workStartHour = UserDefaults.standard.object(forKey: "workStartHour") as? Int ?? 8
        self.workEndHour = UserDefaults.standard.object(forKey: "workEndHour") as? Int ?? 17
        self.showOvertimeReminder = UserDefaults.standard.object(forKey: "showOvertimeReminder") as? Bool ?? true
        // Check actual SMAppService status for launch at login
        self.launchAtLogin = SMAppService.mainApp.status == .enabled
        self.annualVacationDays = UserDefaults.standard.object(forKey: "annualVacationDays") as? Int ?? 30

        // Load projects
        self.projects = []
        self.currentProjectId = nil
        loadProjects()

        if let idString = UserDefaults.standard.string(forKey: "currentProjectId"),
           let id = UUID(uuidString: idString) {
            self.currentProjectId = id
        }
    }
    
    private func updateLaunchAtLogin() {
        do {
            if launchAtLogin {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            #if DEBUG
            print("Failed to update launch at login: \(error)")
            #endif
        }
    }

    // MARK: - Project Management

    private func loadProjects() {
        guard let data = UserDefaults.standard.data(forKey: "projects") else {
            // Create default project if none exist
            projects = [Project(name: "Default", isDefault: true)]
            return
        }

        do {
            projects = try JSONDecoder().decode([Project].self, from: data)
            if projects.isEmpty {
                projects = [Project(name: "Default", isDefault: true)]
            }
        } catch {
            #if DEBUG
            print("Error loading projects: \(error)")
            #endif
            projects = [Project(name: "Default", isDefault: true)]
        }
    }

    private func saveProjects() {
        do {
            let data = try JSONEncoder().encode(projects)
            UserDefaults.standard.set(data, forKey: "projects")
        } catch {
            #if DEBUG
            print("Error saving projects: \(error)")
            #endif
        }
    }

    func addProject(name: String, color: String = "#007AFF") {
        let project = Project(name: name, color: color, isDefault: projects.isEmpty)
        projects.append(project)
    }

    func removeProject(id: UUID) {
        guard projects.count > 1 else { return } // Keep at least one project
        projects.removeAll { $0.id == id }

        // If we removed the default, make the first one default
        if !projects.contains(where: { $0.isDefault }) {
            projects[0].isDefault = true
        }

        // Clear current project if it was removed
        if currentProjectId == id {
            currentProjectId = nil
        }
    }

    func setDefaultProject(id: UUID) {
        for i in projects.indices {
            projects[i].isDefault = (projects[i].id == id)
        }
    }

    func updateProject(id: UUID, name: String, color: String) {
        if let index = projects.firstIndex(where: { $0.id == id }) {
            projects[index].name = name
            projects[index].color = color
        }
    }

    var defaultProject: Project? {
        return projects.first(where: { $0.isDefault }) ?? projects.first
    }

    /// Daily hours derived from weekly hours (for 5-day work week)
    /// Returns the value as Double to preserve fractional hours (e.g., 36h/week = 7.2h/day)
    var expectedDailyHoursFromWeekly: Double {
        return Double(expectedWeeklyHours) / 5.0
    }

    func project(for id: UUID?) -> Project? {
        guard let id = id else { return nil }
        return projects.first(where: { $0.id == id })
    }

    var availableRegions: [(code: String, name: String)] {
        return [
            ("DE-BY", "Bayern (Bavaria)"),
            ("DE-BW", "Baden-Württemberg"),
            ("DE-BE", "Berlin"),
            ("DE-BB", "Brandenburg"),
            ("DE-HB", "Bremen"),
            ("DE-HH", "Hamburg"),
            ("DE-HE", "Hessen"),
            ("DE-MV", "Mecklenburg-Vorpommern"),
            ("DE-NI", "Niedersachsen"),
            ("DE-NW", "Nordrhein-Westfalen"),
            ("DE-RP", "Rheinland-Pfalz"),
            ("DE-SL", "Saarland"),
            ("DE-SN", "Sachsen"),
            ("DE-ST", "Sachsen-Anhalt"),
            ("DE-SH", "Schleswig-Holstein"),
            ("DE-TH", "Thüringen")
        ]
    }
}
