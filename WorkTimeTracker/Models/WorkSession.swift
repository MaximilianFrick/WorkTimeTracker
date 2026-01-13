import Foundation

struct WorkSession: Codable, Identifiable {
    let id: UUID
    let startTime: Date
    let endTime: Date
    let projectId: UUID?
    var breakMinutes: Int

    init(id: UUID = UUID(), startTime: Date, endTime: Date, projectId: UUID? = nil, breakMinutes: Int = 0) {
        self.id = id
        self.startTime = startTime
        self.endTime = endTime
        self.projectId = projectId
        self.breakMinutes = breakMinutes
    }

    // Custom decoder to handle existing data without breakMinutes
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        startTime = try container.decode(Date.self, forKey: .startTime)
        endTime = try container.decode(Date.self, forKey: .endTime)
        projectId = try container.decodeIfPresent(UUID.self, forKey: .projectId)
        breakMinutes = try container.decodeIfPresent(Int.self, forKey: .breakMinutes) ?? 0
    }

    /// Total time span from start to end (without break subtracted)
    var timeSpanSeconds: Int {
        return Int(endTime.timeIntervalSince(startTime))
    }

    /// Actual worked time (time span minus break)
    var durationSeconds: Int {
        return max(0, timeSpanSeconds - (breakMinutes * 60))
    }
}
