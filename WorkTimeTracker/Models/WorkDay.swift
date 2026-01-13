import Foundation

enum AbsenceType: String, Codable {
    case none
    case vacation           // Full vacation day
    case vacationMorning    // Half-day: morning off
    case vacationAfternoon  // Half-day: afternoon off
    case sickLeave          // Full sick day
    case sickLeaveMorning   // Half sick day: morning
    case sickLeaveAfternoon // Half sick day: afternoon

    // Custom decoding to handle old data format
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = try container.decode(String.self)

        // Map old raw values to new ones for backwards compatibility
        switch rawValue {
        case "fullDay": self = .vacation
        case "morning": self = .vacationMorning
        case "afternoon": self = .vacationAfternoon
        default:
            if let type = AbsenceType(rawValue: rawValue) {
                self = type
            } else {
                self = .none
            }
        }
    }
}

// Keep VacationType as an alias for backwards compatibility
typealias VacationType = AbsenceType

struct WorkDay: Codable, Identifiable {
    let id: UUID
    let date: Date
    var sessions: [WorkSession]
    var absenceType: AbsenceType
    var note: String?

    enum CodingKeys: String, CodingKey {
        case id, date, sessions, note
        case absenceType = "vacationType"  // Keep old key for data compatibility
    }

    init(id: UUID = UUID(), date: Date, sessions: [WorkSession] = [], absenceType: AbsenceType = .none, note: String? = nil) {
        self.id = id
        self.date = date
        self.sessions = sessions
        self.absenceType = absenceType
        self.note = note
    }

    // Convenience initializer with old parameter name
    init(id: UUID = UUID(), date: Date, sessions: [WorkSession] = [], vacationType: VacationType, note: String? = nil) {
        self.init(id: id, date: date, sessions: sessions, absenceType: vacationType, note: note)
    }

    var isVacation: Bool {
        return absenceType == .vacation || absenceType == .vacationMorning || absenceType == .vacationAfternoon
    }

    var isSickLeave: Bool {
        return absenceType == .sickLeave || absenceType == .sickLeaveMorning || absenceType == .sickLeaveAfternoon
    }

    var isAbsent: Bool {
        return absenceType != .none
    }

    var isHalfDay: Bool {
        return absenceType == .vacationMorning || absenceType == .vacationAfternoon ||
               absenceType == .sickLeaveMorning || absenceType == .sickLeaveAfternoon
    }

    var isFullDayAbsent: Bool {
        return absenceType == .vacation || absenceType == .sickLeave
    }

    // Backwards compatibility property
    var vacationType: VacationType {
        get { absenceType }
        set { absenceType = newValue }
    }

    var totalSeconds: Int {
        return sessions.reduce(0) { $0 + $1.durationSeconds }
    }

    func totalSeconds(for projectId: UUID?) -> Int {
        return sessions
            .filter { $0.projectId == projectId }
            .reduce(0) { $0 + $1.durationSeconds }
    }
}
