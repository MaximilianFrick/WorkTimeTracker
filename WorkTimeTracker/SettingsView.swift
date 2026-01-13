import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settingsManager: SettingsManager
    @EnvironmentObject var timeManager: TimeManager

    var body: some View {
        TabView {
            GeneralSettingsView()
                .tabItem {
                    Label("General", systemImage: "gear")
                }

            WorkHoursSettingsView()
                .tabItem {
                    Label("Work Hours", systemImage: "clock")
                }

            ProjectsSettingsView()
                .tabItem {
                    Label("Projects", systemImage: "folder")
                }

            HolidaysSettingsView()
                .tabItem {
                    Label("Holidays", systemImage: "calendar")
                }
        }
        .frame(width: 500, height: 350)
        .environmentObject(settingsManager)
        .environmentObject(timeManager)
    }
}

struct GeneralSettingsView: View {
    @EnvironmentObject var settingsManager: SettingsManager

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GroupBox("Region") {
                Picker("Region", selection: $settingsManager.region) {
                    ForEach(settingsManager.availableRegions, id: \.code) { region in
                        Text(region.name).tag(region.code)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            GroupBox("Startup") {
                Toggle("Launch at Login", isOn: $settingsManager.launchAtLogin)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            GroupBox("Notifications") {
                Toggle("Show overtime reminder after work hours", isOn: $settingsManager.showOvertimeReminder)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            GroupBox("Vacation") {
                HStack {
                    Text("Annual vacation days:")
                    Spacer()
                    Text("\(settingsManager.annualVacationDays) days")
                        .foregroundColor(.secondary)
                    Stepper("", value: $settingsManager.annualVacationDays, in: 0...45)
                        .labelsHidden()
                }
                .frame(maxWidth: .infinity)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
    }
}

struct WorkHoursSettingsView: View {
    @EnvironmentObject var settingsManager: SettingsManager

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GroupBox("Daily Target") {
                HStack {
                    Text("Expected hours per day:")
                    Spacer()
                    Text("\(settingsManager.expectedDailyHours)h")
                        .foregroundColor(.secondary)
                    Stepper("", value: $settingsManager.expectedDailyHours, in: 1...12)
                        .labelsHidden()
                }
                .frame(maxWidth: .infinity)
            }

            GroupBox("Weekly Target") {
                HStack {
                    Text("Expected hours per week:")
                    Spacer()
                    Text("\(settingsManager.expectedWeeklyHours)h")
                        .foregroundColor(.secondary)
                    Stepper("", value: $settingsManager.expectedWeeklyHours, in: 1...60)
                        .labelsHidden()
                }
                .frame(maxWidth: .infinity)
            }

            GroupBox("Work Time Boundaries") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Work starts at:")
                        Spacer()
                        Picker("", selection: $settingsManager.workStartHour) {
                            ForEach(5...12, id: \.self) { hour in
                                Text(String(format: "%02d:00", hour)).tag(hour)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 100)
                    }

                    HStack {
                        Text("Work ends at:")
                        Spacer()
                        Picker("", selection: $settingsManager.workEndHour) {
                            ForEach(14...22, id: \.self) { hour in
                                Text(String(format: "%02d:00", hour)).tag(hour)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 100)
                    }

                    Text("You'll get a reminder if you're still working after \(settingsManager.workEndHour):00")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
    }
}

struct ProjectsSettingsView: View {
    @EnvironmentObject var settingsManager: SettingsManager
    @State private var newProjectName = ""
    @State private var editingProject: Project?
    @State private var editName = ""
    @State private var editColor = "#007AFF"

    private let colorOptions = [
        "#007AFF", // Blue
        "#34C759", // Green
        "#FF9500", // Orange
        "#FF3B30", // Red
        "#AF52DE", // Purple
        "#5856D6", // Indigo
        "#FF2D55", // Pink
        "#00C7BE"  // Teal
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Projects")
                .font(.headline)

            // Project list
            List {
                ForEach(settingsManager.projects) { project in
                    HStack {
                        Circle()
                            .fill(Color(hex: project.color) ?? .blue)
                            .frame(width: 12, height: 12)

                        Text(project.name)
                            .font(.body)

                        Spacer()

                        if project.isDefault {
                            Text("Default")
                                .font(.caption)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.blue.opacity(0.2))
                                .cornerRadius(4)
                        }

                        Button(action: { startEditing(project) }) {
                            Image(systemName: "pencil")
                        }
                        .buttonStyle(.plain)

                        Button(action: { settingsManager.removeProject(id: project.id) }) {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.plain)
                        .disabled(settingsManager.projects.count <= 1)
                    }
                    .contextMenu {
                        Button("Set as Default") {
                            settingsManager.setDefaultProject(id: project.id)
                        }
                        .disabled(project.isDefault)

                        Divider()

                        Button("Delete", role: .destructive) {
                            settingsManager.removeProject(id: project.id)
                        }
                        .disabled(settingsManager.projects.count <= 1)
                    }
                }
            }
            .frame(minHeight: 120)

            // Add new project
            HStack {
                TextField("New project name", text: $newProjectName)
                    .textFieldStyle(.roundedBorder)

                Button(action: addProject) {
                    Label("Add", systemImage: "plus")
                }
                .disabled(newProjectName.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            Text("The default project is auto-selected when starting a new session.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .sheet(item: $editingProject) { project in
            EditProjectSheet(
                project: project,
                name: $editName,
                color: $editColor,
                colorOptions: colorOptions,
                onSave: {
                    settingsManager.updateProject(id: project.id, name: editName, color: editColor)
                    editingProject = nil
                },
                onCancel: {
                    editingProject = nil
                }
            )
        }
    }

    private func addProject() {
        let name = newProjectName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        settingsManager.addProject(name: name)
        newProjectName = ""
    }

    private func startEditing(_ project: Project) {
        editName = project.name
        editColor = project.color
        editingProject = project
    }
}

struct EditProjectSheet: View {
    let project: Project
    @Binding var name: String
    @Binding var color: String
    let colorOptions: [String]
    let onSave: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Text("Edit Project")
                .font(.headline)

            TextField("Project Name", text: $name)
                .textFieldStyle(.roundedBorder)

            HStack {
                Text("Color:")
                ForEach(colorOptions, id: \.self) { colorHex in
                    Circle()
                        .fill(Color(hex: colorHex) ?? .blue)
                        .frame(width: 24, height: 24)
                        .overlay(
                            Circle()
                                .stroke(color == colorHex ? Color.primary : Color.clear, lineWidth: 2)
                        )
                        .onTapGesture {
                            color = colorHex
                        }
                }
            }

            HStack {
                Button("Cancel", action: onCancel)
                    .keyboardShortcut(.cancelAction)

                Button("Save", action: onSave)
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding()
        .frame(width: 350)
    }
}

struct HolidaysSettingsView: View {
    @EnvironmentObject var settingsManager: SettingsManager

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Public Holidays for \(regionName)")
                .font(.headline)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(upcomingHolidays, id: \.date) { holiday in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(holiday.name)
                                    .font(.body)
                                Text(formatDate(holiday.date))
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            if isUpcoming(holiday.date) {
                                Text("Upcoming")
                                    .font(.caption)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2)
                                    .background(Color.green.opacity(0.2))
                                    .cornerRadius(4)
                            }
                        }
                        .padding(.vertical, 4)
                        Divider()
                    }
                }
            }

            Text("Holidays are automatically excluded from overtime calculations.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
    }

    private var regionName: String {
        settingsManager.availableRegions.first(where: { $0.code == settingsManager.region })?.name ?? "Germany"
    }

    private var upcomingHolidays: [Holiday] {
        HolidayManager.shared.getHolidays(for: Calendar.current.component(.year, from: Date()), region: settingsManager.region)
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.locale = Locale(identifier: "de_DE")
        return formatter.string(from: date)
    }

    private func isUpcoming(_ date: Date) -> Bool {
        return date >= Date() && date <= Calendar.current.date(byAdding: .day, value: 30, to: Date())!
    }
}

// MARK: - Color Extension

extension Color {
    init?(hex: String) {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")

        var rgb: UInt64 = 0
        guard Scanner(string: hexSanitized).scanHexInt64(&rgb) else { return nil }

        let r = Double((rgb & 0xFF0000) >> 16) / 255.0
        let g = Double((rgb & 0x00FF00) >> 8) / 255.0
        let b = Double(rgb & 0x0000FF) / 255.0

        self.init(red: r, green: g, blue: b)
    }
}

#Preview {
    SettingsView()
        .environmentObject(SettingsManager())
        .environmentObject(TimeManager())
}
