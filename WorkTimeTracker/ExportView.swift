import SwiftUI

struct ExportView: View {
    @EnvironmentObject var timeManager: TimeManager
    @EnvironmentObject var settingsManager: SettingsManager

    enum DateRangeOption: String, CaseIterable {
        case thisMonth = "This Month"
        case lastMonth = "Last Month"
        case thisYear = "This Year"
        case custom = "Custom Range"
    }

    @State private var dateRangeOption: DateRangeOption = .thisMonth
    @State private var customStartDate = Date()
    @State private var customEndDate = Date()
    @State private var selectedProjectIds: Set<UUID> = []
    @State private var includeAllProjects = true
    @State private var includeSummary = true

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Export Work Time Data")
                .font(.headline)

            // Date Range Selection
            GroupBox("Date Range") {
                VStack(alignment: .leading, spacing: 12) {
                    Picker("Range", selection: $dateRangeOption) {
                        ForEach(DateRangeOption.allCases, id: \.self) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)

                    if dateRangeOption == .custom {
                        HStack {
                            DatePicker("From:", selection: $customStartDate, displayedComponents: .date)
                            DatePicker("To:", selection: $customEndDate, displayedComponents: .date)
                        }
                    }

                    Text(dateRangeDescription)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 4)
            }

            // Project Selection
            GroupBox("Projects") {
                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Include all projects", isOn: $includeAllProjects)

                    if !includeAllProjects {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(settingsManager.projects) { project in
                                    Toggle(isOn: Binding(
                                        get: { selectedProjectIds.contains(project.id) },
                                        set: { isSelected in
                                            if isSelected {
                                                selectedProjectIds.insert(project.id)
                                            } else {
                                                selectedProjectIds.remove(project.id)
                                            }
                                        }
                                    )) {
                                        HStack {
                                            Circle()
                                                .fill(Color(hex: project.color) ?? .blue)
                                                .frame(width: 8, height: 8)
                                            Text(project.name)
                                        }
                                    }
                                    .toggleStyle(.checkbox)
                                }
                            }
                        }
                        .frame(maxHeight: 100)
                    }
                }
                .padding(.vertical, 4)
            }

            // Options
            GroupBox("Options") {
                Toggle("Include summary section", isOn: $includeSummary)
                    .padding(.vertical, 4)
            }

            Spacer()

            // Export Button
            HStack {
                Spacer()

                Button("Export CSV") {
                    exportCSV()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .frame(width: 450, height: 350)
    }

    private var dateRangeDescription: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.locale = Locale(identifier: "de_DE")

        let (start, end) = getDateRange()
        return "\(formatter.string(from: start)) - \(formatter.string(from: end))"
    }

    private func getDateRange() -> (Date, Date) {
        let calendar = Calendar.current
        let now = Date()

        switch dateRangeOption {
        case .thisMonth:
            let start = calendar.date(from: calendar.dateComponents([.year, .month], from: now))!
            let end = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: start)!
            return (start, min(end, now))

        case .lastMonth:
            let thisMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: now))!
            let start = calendar.date(byAdding: .month, value: -1, to: thisMonth)!
            let end = calendar.date(byAdding: .day, value: -1, to: thisMonth)!
            return (start, end)

        case .thisYear:
            let start = calendar.date(from: calendar.dateComponents([.year], from: now))!
            return (start, now)

        case .custom:
            return (customStartDate, customEndDate)
        }
    }

    private func exportCSV() {
        let (startDate, endDate) = getDateRange()
        let projectIds = includeAllProjects ? nil : selectedProjectIds

        let exportManager = ExportManager(timeManager: timeManager, settingsManager: settingsManager)

        let csv = exportManager.exportToCSV(
            startDate: startDate,
            endDate: endDate,
            projectIds: projectIds,
            includeSummary: includeSummary
        )

        let projectName: String?
        if includeAllProjects {
            projectName = nil
        } else if selectedProjectIds.count == 1, let id = selectedProjectIds.first {
            projectName = settingsManager.project(for: id)?.name
        } else {
            projectName = "Selected"
        }

        let filename = exportManager.generateFilename(
            startDate: startDate,
            endDate: endDate,
            projectName: projectName
        )

        exportManager.saveCSV(content: csv, suggestedName: filename)
    }
}

#Preview {
    ExportView()
        .environmentObject(TimeManager())
        .environmentObject(SettingsManager())
}
