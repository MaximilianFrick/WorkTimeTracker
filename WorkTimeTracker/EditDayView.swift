import SwiftUI

struct EditDayView: View {
    let date: Date
    @ObservedObject var timeManager: TimeManager
    @ObservedObject var settingsManager: SettingsManager
    let onDismiss: () -> Void

    @State private var sessions: [EditableSession] = []
    @State private var showAddSession = false
    @State private var breakMinutes: String = ""

    var body: some View {
        VStack(spacing: 0) {
            // Header with undo/redo
            HStack {
                VStack(alignment: .leading) {
                    Text(formatDate(date))
                        .font(.headline)
                    Text("Total: \(formatDuration(totalSeconds))")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()

                // Undo/Redo buttons
                HStack(spacing: 4) {
                    Button(action: {
                        timeManager.undo()
                        loadSessions()
                    }) {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    .buttonStyle(.plain)
                    .disabled(!timeManager.canUndo)
                    .help("Undo (⌘Z)")
                    .keyboardShortcut("z", modifiers: .command)

                    Button(action: {
                        timeManager.redo()
                        loadSessions()
                    }) {
                        Image(systemName: "arrow.uturn.forward")
                    }
                    .buttonStyle(.plain)
                    .disabled(!timeManager.canRedo)
                    .help("Redo (⇧⌘Z)")
                    .keyboardShortcut("z", modifiers: [.command, .shift])
                }

                Button("Done") {
                    onDismiss()
                }
            }
            .padding()

            Divider()

            // Sessions list
            if sessions.isEmpty {
                VStack {
                    Spacer()
                    Text("No sessions recorded")
                        .foregroundColor(.secondary)
                    Spacer()
                }
            } else {
                List {
                    ForEach(sessions) { session in
                        SessionRow(
                            session: session,
                            projects: settingsManager.projects,
                            onUpdate: { updated in
                                updateSession(updated)
                            },
                            onDelete: {
                                deleteSession(session)
                            }
                        )
                    }
                }
            }

            Divider()

            // Add session button
            HStack {
                Button(action: { showAddSession = true }) {
                    Label("Add Session", systemImage: "plus")
                }
                Spacer()

                // Quick add buttons
                Text("Quick add:")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Button("4h") { quickAdd(hours: 4) }
                    .buttonStyle(.bordered)
                Button("8h") { quickAdd(hours: 8) }
                    .buttonStyle(.bordered)
            }
            .padding(.horizontal)
            .padding(.top)

            // Deduct break time
            HStack {
                Text("Deduct break:")
                    .font(.caption)
                    .foregroundColor(.secondary)

                TextField("min", text: $breakMinutes)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 50)
                    .onSubmit { deductBreak() }

                Button("Deduct") { deductBreak() }
                    .buttonStyle(.bordered)
                    .disabled(sessions.isEmpty || Int(breakMinutes) == nil || Int(breakMinutes)! <= 0)

                Spacer()
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .frame(width: 450, height: 400)
        .onAppear {
            loadSessions()
        }
        .sheet(isPresented: $showAddSession) {
            AddSessionSheet(
                date: date,
                projects: settingsManager.projects,
                onSave: { start, end, projectId in
                    addSession(start: start, end: end, projectId: projectId)
                    showAddSession = false
                },
                onCancel: {
                    showAddSession = false
                }
            )
        }
    }

    private var totalSeconds: Int {
        sessions.reduce(0) { $0 + $1.durationSeconds }
    }

    private func loadSessions() {
        let calendar = Calendar.current

        if calendar.isDateInToday(date) {
            sessions = timeManager.todaySessions.map { EditableSession(from: $0) }.sorted { $0.startTime < $1.startTime }
        } else if let workDay = timeManager.allWorkDays.first(where: { calendar.isDate($0.date, inSameDayAs: date) }) {
            sessions = workDay.sessions.map { EditableSession(from: $0) }.sorted { $0.startTime < $1.startTime }
        } else {
            sessions = []
        }
    }

    private func saveSessions(actionName: String) {
        let workSessions = sessions.map { $0.toWorkSession() }
        timeManager.updateSessions(for: date, newSessions: workSessions, actionName: actionName)
    }

    private func addSession(start: Date, end: Date, projectId: UUID?) {
        let session = EditableSession(
            id: UUID(),
            startTime: start,
            endTime: end,
            projectId: projectId
        )
        sessions.append(session)
        sessions.sort { $0.startTime < $1.startTime }
        saveSessions(actionName: "Add Session")
    }

    private func updateSession(_ session: EditableSession) {
        if let index = sessions.firstIndex(where: { $0.id == session.id }) {
            sessions[index] = session
            saveSessions(actionName: "Edit Session")
        }
    }

    private func deleteSession(_ session: EditableSession) {
        sessions.removeAll { $0.id == session.id }
        saveSessions(actionName: "Delete Session")
    }

    private func quickAdd(hours: Int) {
        let calendar = Calendar.current
        var startComponents = calendar.dateComponents([.year, .month, .day], from: date)
        startComponents.hour = 8
        startComponents.minute = 0

        guard let start = calendar.date(from: startComponents),
              let end = calendar.date(byAdding: .hour, value: hours, to: start) else {
            return
        }

        // Use default project for quick add
        let defaultProjectId = settingsManager.projects.first(where: { $0.isDefault })?.id
        addSession(start: start, end: end, projectId: defaultProjectId)
    }

    private func deductBreak() {
        guard let minutes = Int(breakMinutes), minutes > 0, !sessions.isEmpty else { return }

        // Find the last session to add break to
        guard let lastIndex = sessions.indices.last else { return }

        let session = sessions[lastIndex]
        let newBreakMinutes = session.breakMinutes + minutes

        // Make sure break doesn't exceed session time span
        let maxBreakMinutes = session.timeSpanSeconds / 60
        guard newBreakMinutes < maxBreakMinutes else { return }

        // Add to break minutes
        sessions[lastIndex].breakMinutes = newBreakMinutes

        saveSessions(actionName: "Deduct Break")
        breakMinutes = ""
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .full
        formatter.locale = Locale(identifier: "de_DE")
        return formatter.string(from: date)
    }

    private func formatDuration(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        return "\(hours)h \(minutes)m"
    }
}

struct EditableSession: Identifiable {
    let id: UUID
    var startTime: Date
    var endTime: Date
    var projectId: UUID?
    var breakMinutes: Int

    var timeSpanSeconds: Int {
        Int(endTime.timeIntervalSince(startTime))
    }

    var durationSeconds: Int {
        max(0, timeSpanSeconds - (breakMinutes * 60))
    }

    init(id: UUID = UUID(), startTime: Date, endTime: Date, projectId: UUID? = nil, breakMinutes: Int = 0) {
        self.id = id
        self.startTime = startTime
        self.endTime = endTime
        self.projectId = projectId
        self.breakMinutes = breakMinutes
    }

    init(from session: WorkSession) {
        self.id = session.id
        self.startTime = session.startTime
        self.endTime = session.endTime
        self.projectId = session.projectId
        self.breakMinutes = session.breakMinutes
    }

    func toWorkSession() -> WorkSession {
        WorkSession(id: id, startTime: startTime, endTime: endTime, projectId: projectId, breakMinutes: breakMinutes)
    }
}

struct SessionRow: View {
    let session: EditableSession
    let projects: [Project]
    let onUpdate: (EditableSession) -> Void
    let onDelete: () -> Void

    @State private var isEditing = false
    @State private var editStart: Date
    @State private var editEnd: Date
    @State private var editProjectId: UUID?
    @State private var editBreakMinutes: String

    init(session: EditableSession, projects: [Project], onUpdate: @escaping (EditableSession) -> Void, onDelete: @escaping () -> Void) {
        self.session = session
        self.projects = projects
        self.onUpdate = onUpdate
        self.onDelete = onDelete
        self._editStart = State(initialValue: session.startTime)
        self._editEnd = State(initialValue: session.endTime)
        self._editProjectId = State(initialValue: session.projectId)
        self._editBreakMinutes = State(initialValue: session.breakMinutes > 0 ? "\(session.breakMinutes)" : "")
    }

    var body: some View {
        if isEditing {
            VStack(alignment: .leading, spacing: 6) {
                // Time pickers in compact row
                HStack(spacing: 12) {
                    DatePicker("", selection: $editStart, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .frame(width: 80)
                    Text("-")
                        .foregroundColor(.secondary)
                    DatePicker("", selection: $editEnd, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .frame(width: 80)

                    Spacer()

                    // Duration display
                    Text(formatEditDuration())
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                }

                // Project, break, and actions
                HStack {
                    Picker("", selection: $editProjectId) {
                        Text("No Project").tag(nil as UUID?)
                        ForEach(projects) { project in
                            Text(project.name).tag(project.id as UUID?)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 120)

                    Text("Break:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    TextField("0", text: $editBreakMinutes)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 40)
                    Text("min")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Spacer()

                    Button("Cancel") {
                        isEditing = false
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.secondary)

                    Button("Save") {
                        var updated = session
                        updated.startTime = editStart
                        updated.endTime = editEnd
                        updated.projectId = editProjectId
                        updated.breakMinutes = Int(editBreakMinutes) ?? 0
                        onUpdate(updated)
                        isEditing = false
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(.vertical, 4)
        } else {
            HStack {
                if let projectId = session.projectId,
                   let project = projects.first(where: { $0.id == projectId }) {
                    Circle()
                        .fill(Color(hex: project.color) ?? .blue)
                        .frame(width: 8, height: 8)
                    Text(project.name)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Text("\(formatTime(session.startTime)) - \(formatTime(session.endTime))")

                // Show break time if any
                if session.breakMinutes > 0 {
                    Text("(\(session.breakMinutes)m break)")
                        .font(.caption)
                        .foregroundColor(.orange)
                }

                Spacer()

                Text(formatDuration(session.durationSeconds))
                    .monospacedDigit()
                    .foregroundColor(.secondary)

                Button(action: { isEditing = true }) {
                    Image(systemName: "pencil")
                }
                .buttonStyle(.plain)

                Button(action: onDelete) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.plain)
                .foregroundColor(.red)
            }
        }
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private func formatDuration(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        return String(format: "%d:%02d", hours, minutes)
    }

    private func formatEditDuration() -> String {
        let seconds = Int(editEnd.timeIntervalSince(editStart))
        guard seconds > 0 else { return "0:00" }
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        return String(format: "%dh %02dm", hours, minutes)
    }
}

struct AddSessionSheet: View {
    let date: Date
    let projects: [Project]
    let onSave: (Date, Date, UUID?) -> Void
    let onCancel: () -> Void

    @State private var startTime: Date
    @State private var endTime: Date
    @State private var selectedProjectId: UUID?

    init(date: Date, projects: [Project], onSave: @escaping (Date, Date, UUID?) -> Void, onCancel: @escaping () -> Void) {
        self.date = date
        self.projects = projects
        self.onSave = onSave
        self.onCancel = onCancel

        // Default to 8:00 - 17:00
        let calendar = Calendar.current
        var startComponents = calendar.dateComponents([.year, .month, .day], from: date)
        startComponents.hour = 8
        startComponents.minute = 0
        let defaultStart = calendar.date(from: startComponents) ?? date

        var endComponents = calendar.dateComponents([.year, .month, .day], from: date)
        endComponents.hour = 17
        endComponents.minute = 0
        let defaultEnd = calendar.date(from: endComponents) ?? date

        self._startTime = State(initialValue: defaultStart)
        self._endTime = State(initialValue: defaultEnd)

        // Default to the user's default project
        let defaultProject = projects.first(where: { $0.isDefault })
        self._selectedProjectId = State(initialValue: defaultProject?.id)
    }

    var body: some View {
        VStack(spacing: 20) {
            Text("Add Session")
                .font(.headline)

            Text(formatDate(date))
                .font(.subheadline)
                .foregroundColor(.secondary)

            GroupBox {
                VStack(spacing: 12) {
                    DatePicker("Start Time", selection: $startTime, displayedComponents: .hourAndMinute)
                    DatePicker("End Time", selection: $endTime, displayedComponents: .hourAndMinute)
                }
            }

            GroupBox {
                Picker("Project (optional)", selection: $selectedProjectId) {
                    Text("None").tag(nil as UUID?)
                    ForEach(projects) { project in
                        HStack {
                            Circle()
                                .fill(Color(hex: project.color) ?? .blue)
                                .frame(width: 8, height: 8)
                            Text(project.name)
                        }
                        .tag(project.id as UUID?)
                    }
                }
            }

            Text("Duration: \(formatDuration(Int(endTime.timeIntervalSince(startTime))))")
                .font(.subheadline)
                .foregroundColor(.secondary)

            HStack {
                Button("Cancel", action: onCancel)
                    .keyboardShortcut(.cancelAction)

                Spacer()

                Button("Add Session") {
                    onSave(startTime, endTime, selectedProjectId)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(endTime <= startTime)
            }
        }
        .padding()
        .frame(width: 350)
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.locale = Locale(identifier: "de_DE")
        return formatter.string(from: date)
    }

    private func formatDuration(_ seconds: Int) -> String {
        guard seconds > 0 else { return "0h 0m" }
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        return "\(hours)h \(minutes)m"
    }
}

#Preview {
    EditDayView(
        date: Date(),
        timeManager: TimeManager(),
        settingsManager: SettingsManager(),
        onDismiss: {}
    )
}
