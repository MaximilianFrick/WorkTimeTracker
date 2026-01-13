import Foundation

struct Project: Codable, Identifiable, Hashable {
    let id: UUID
    var name: String
    var color: String // Hex color for UI distinction
    var isDefault: Bool

    init(id: UUID = UUID(), name: String, color: String = "#007AFF", isDefault: Bool = false) {
        self.id = id
        self.name = name
        self.color = color
        self.isDefault = isDefault
    }

    static let none = Project(id: UUID(uuidString: "00000000-0000-0000-0000-000000000000")!, name: "No Project", color: "#8E8E93", isDefault: false)
}
