import AppKit
import SwiftUI
import Combine

class StatusBarController: ObservableObject {
    private var statusBar: NSStatusBar
    private var statusItem: NSStatusItem
    private var menu: NSMenu
    private var timeManager: TimeManager
    private var settingsManager: SettingsManager
    private var cancellables = Set<AnyCancellable>()

    // Menu items that need updating
    private var timerMenuItem: NSMenuItem?
    private var startPauseMenuItem: NSMenuItem?
    private var projectMenuItem: NSMenuItem?
    private var projectSubmenu: NSMenu?
    private var editTodayMenuItem: NSMenuItem?

    // Window references to prevent deallocation
    private var settingsWindow: NSWindow?
    private var statisticsWindow: NSWindow?
    private var vacationWindow: NSWindow?
    private var exportWindow: NSWindow?
    private var editDayWindow: NSWindow?

    init(timeManager: TimeManager, settingsManager: SettingsManager) {
        self.timeManager = timeManager
        self.settingsManager = settingsManager
        self.statusBar = NSStatusBar.system
        self.statusItem = statusBar.statusItem(withLength: NSStatusItem.variableLength)
        self.menu = NSMenu()

        setupStatusItem()
        setupMenu()
        setupBindings()
    }

    private func setupStatusItem() {
        if statusItem.button != nil {
            updateStatusBarTitle()
        }
        statusItem.menu = menu
    }

    private func setupMenu() {
        // --- Timer Section ---
        timerMenuItem = NSMenuItem(title: "Today: 0h 0m | 8h left", action: nil, keyEquivalent: "")
        timerMenuItem?.isEnabled = false
        menu.addItem(timerMenuItem!)

        menu.addItem(NSMenuItem.separator())

        // Start/Pause button (⌘S)
        startPauseMenuItem = NSMenuItem(title: "Start", action: #selector(toggleTimer), keyEquivalent: "s")
        startPauseMenuItem?.keyEquivalentModifierMask = [.command]
        startPauseMenuItem?.target = self
        menu.addItem(startPauseMenuItem!)

        // Take Break button (⌘B) - only visible when running
        let breakItem = NSMenuItem(title: "Take Break", action: #selector(takeBreak), keyEquivalent: "b")
        breakItem.keyEquivalentModifierMask = [.command]
        breakItem.target = self
        menu.addItem(breakItem)

        // Project selection (inline submenu)
        projectMenuItem = NSMenuItem(title: "Project: None", action: nil, keyEquivalent: "")
        projectSubmenu = NSMenu()
        projectMenuItem?.submenu = projectSubmenu
        menu.addItem(projectMenuItem!)

        menu.addItem(NSMenuItem.separator())

        // --- Quick Actions ---
        editTodayMenuItem = NSMenuItem(title: "Edit Today...", action: #selector(showEditToday), keyEquivalent: "e")
        editTodayMenuItem?.keyEquivalentModifierMask = [.command]
        editTodayMenuItem?.target = self
        menu.addItem(editTodayMenuItem!)

        // Quick Add submenu
        let quickAddItem = NSMenuItem(title: "Quick Add", action: nil, keyEquivalent: "")
        let quickAddMenu = NSMenu()

        let add1h = NSMenuItem(title: "+1 hour", action: #selector(quickAdd1h), keyEquivalent: "1")
        add1h.keyEquivalentModifierMask = [.command, .shift]
        add1h.target = self
        quickAddMenu.addItem(add1h)

        let add4h = NSMenuItem(title: "+4 hours", action: #selector(quickAdd4h), keyEquivalent: "4")
        add4h.keyEquivalentModifierMask = [.command, .shift]
        add4h.target = self
        quickAddMenu.addItem(add4h)

        let add8h = NSMenuItem(title: "+8 hours", action: #selector(quickAdd8h), keyEquivalent: "8")
        add8h.keyEquivalentModifierMask = [.command, .shift]
        add8h.target = self
        quickAddMenu.addItem(add8h)

        quickAddItem.submenu = quickAddMenu
        menu.addItem(quickAddItem)

        menu.addItem(NSMenuItem.separator())

        // --- Views ---
        let statsItem = NSMenuItem(title: "Statistics...", action: #selector(showStatistics), keyEquivalent: "t")
        statsItem.keyEquivalentModifierMask = [.command]
        statsItem.target = self
        menu.addItem(statsItem)

        let vacationItem = NSMenuItem(title: "Absence...", action: #selector(showVacation), keyEquivalent: "a")
        vacationItem.keyEquivalentModifierMask = [.command]
        vacationItem.target = self
        menu.addItem(vacationItem)

        let exportItem = NSMenuItem(title: "Export...", action: #selector(showExport), keyEquivalent: "")
        exportItem.target = self
        menu.addItem(exportItem)

        menu.addItem(NSMenuItem.separator())

        // --- Settings & Quit ---
        let settingsItem = NSMenuItem(title: "Settings...", action: #selector(showSettings), keyEquivalent: ",")
        settingsItem.keyEquivalentModifierMask = [.command]
        settingsItem.target = self
        menu.addItem(settingsItem)

        let quitItem = NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q")
        quitItem.keyEquivalentModifierMask = [.command]
        quitItem.target = self
        menu.addItem(quitItem)

        // Initial project submenu setup
        updateProjectSubmenu()
    }

    private func setupBindings() {
        // Update every second when running
        Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.updateDisplay()
            }
            .store(in: &cancellables)

        // Listen to timer state changes
        timeManager.$isRunning
            .sink { [weak self] isRunning in
                self?.updateStartPauseButton(isRunning: isRunning)
                self?.updateStatusBarTitle()
            }
            .store(in: &cancellables)

        // Listen to current project changes
        timeManager.$currentProjectId
            .sink { [weak self] _ in
                self?.updateProjectDisplay()
            }
            .store(in: &cancellables)

        // Listen to project list changes
        settingsManager.$projects
            .sink { [weak self] _ in
                self?.updateProjectSubmenu()
            }
            .store(in: &cancellables)
    }

    private func updateDisplay() {
        updateStatusBarTitle()
        updateTimerMenuItem()
        updateProjectDisplay()
    }

    private func updateStatusBarTitle() {
        let elapsed = timeManager.todayTotalSeconds
        let hours = elapsed / 3600
        let minutes = (elapsed % 3600) / 60

        // Calculate remaining time for today (use weekly hours / 5 for accuracy)
        let expectedDaily = Int(settingsManager.expectedDailyHoursFromWeekly * 3600)
        let remaining = max(0, expectedDaily - elapsed)
        let remainingHours = remaining / 3600
        let remainingMinutes = (remaining % 3600) / 60

        // Show status: running, on break, or idle
        let icon: String
        if timeManager.isRunning {
            icon = "▶"
        } else if elapsed > 0 {
            icon = "☕" // On break (has worked today)
        } else {
            icon = "⏸" // Idle (no work yet)
        }

        if let button = statusItem.button {
            if remaining > 0 {
                button.title = String(format: " %@ %dh%02dm | %dh%02dm", icon, hours, minutes, remainingHours, remainingMinutes)
            } else {
                // Overtime for the day
                let overtime = elapsed - expectedDaily
                let otHours = overtime / 3600
                let otMinutes = (overtime % 3600) / 60
                button.title = String(format: " %@ %dh%02dm | +%dh%02dm", icon, hours, minutes, otHours, otMinutes)
            }
        }
    }

    private func updateTimerMenuItem() {
        let todaySeconds = timeManager.todayTotalSeconds
        let todayHours = todaySeconds / 3600
        let todayMinutes = (todaySeconds % 3600) / 60

        // Use weekly hours / 5 for accuracy
        let expectedDaily = Int(settingsManager.expectedDailyHoursFromWeekly * 3600)
        let remaining = expectedDaily - todaySeconds

        if remaining > 0 {
            let remainingHours = remaining / 3600
            let remainingMinutes = (remaining % 3600) / 60
            timerMenuItem?.title = String(format: "Today: %dh %dm | %dh %dm left", todayHours, todayMinutes, remainingHours, remainingMinutes)
        } else {
            let overtime = -remaining
            let otHours = overtime / 3600
            let otMinutes = (overtime % 3600) / 60
            timerMenuItem?.title = String(format: "Today: %dh %dm | +%dh %dm overtime", todayHours, todayMinutes, otHours, otMinutes)
        }
    }

    private func updateStartPauseButton(isRunning: Bool) {
        if isRunning {
            startPauseMenuItem?.title = "Pause (⌘S)"
        } else {
            startPauseMenuItem?.title = "Start (⌘S)"
        }
    }

    // MARK: - Project Menu

    private func updateProjectSubmenu() {
        projectSubmenu?.removeAllItems()

        // None option
        let noneItem = NSMenuItem(title: "None", action: #selector(selectProject(_:)), keyEquivalent: "")
        noneItem.target = self
        noneItem.representedObject = nil
        noneItem.state = timeManager.currentProjectId == nil ? .on : .off
        projectSubmenu?.addItem(noneItem)

        projectSubmenu?.addItem(NSMenuItem.separator())

        // Add each project
        for project in settingsManager.projects {
            let item = NSMenuItem(title: project.name, action: #selector(selectProject(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = project.id
            item.state = timeManager.currentProjectId == project.id ? .on : .off
            projectSubmenu?.addItem(item)
        }

        projectSubmenu?.addItem(NSMenuItem.separator())

        // Manage projects option
        let manageItem = NSMenuItem(title: "Manage Projects...", action: #selector(showSettings), keyEquivalent: "")
        manageItem.target = self
        projectSubmenu?.addItem(manageItem)

        updateProjectDisplay()
    }

    private func updateProjectDisplay() {
        if let projectId = timeManager.currentProjectId,
           let project = settingsManager.project(for: projectId) {
            projectMenuItem?.title = "Project: \(project.name)"
        } else {
            projectMenuItem?.title = "Project: None"
        }

        // Update checkmarks in submenu
        if let submenu = projectSubmenu {
            for item in submenu.items {
                if let projectId = item.representedObject as? UUID {
                    item.state = projectId == timeManager.currentProjectId ? .on : .off
                } else if item.representedObject == nil && item.title == "None" {
                    item.state = timeManager.currentProjectId == nil ? .on : .off
                }
            }
        }
    }

    // MARK: - Actions

    @objc private func toggleTimer() {
        if timeManager.isRunning {
            timeManager.pause()
        } else {
            timeManager.start()
        }
    }

    @objc private func takeBreak() {
        if timeManager.isRunning {
            timeManager.pause()
        }
    }

    @objc private func selectProject(_ sender: NSMenuItem) {
        let projectId = sender.representedObject as? UUID
        timeManager.setCurrentProject(projectId)
        updateProjectSubmenu()
    }

    @objc private func showEditToday() {
        if let window = editDayWindow, window.isVisible {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 450, height: 400),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Edit Today"
        window.contentView = NSHostingView(rootView: EditDayView(
            date: Date(),
            timeManager: timeManager,
            settingsManager: settingsManager,
            onDismiss: { [weak window] in window?.close() }
        ))
        window.center()
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        editDayWindow = window
    }

    @objc private func quickAdd1h() {
        quickAddHours(1)
    }

    @objc private func quickAdd4h() {
        quickAddHours(4)
    }

    @objc private func quickAdd8h() {
        quickAddHours(8)
    }

    private func quickAddHours(_ hours: Int) {
        let calendar = Calendar.current
        let now = Date()
        var startComponents = calendar.dateComponents([.year, .month, .day], from: now)
        startComponents.hour = 8
        startComponents.minute = 0

        guard let start = calendar.date(from: startComponents),
              let end = calendar.date(byAdding: .hour, value: hours, to: start) else {
            return
        }

        let defaultProjectId = settingsManager.defaultProject?.id
        let session = WorkSession(startTime: start, endTime: end, projectId: defaultProjectId)
        timeManager.todaySessions.append(session)
        timeManager.saveData()
    }

    @objc private func showStatistics() {
        if let window = statisticsWindow, window.isVisible {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 400),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Work Time Statistics"
        window.contentView = NSHostingView(rootView: StatisticsView()
            .environmentObject(timeManager)
            .environmentObject(settingsManager))
        window.center()
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        statisticsWindow = window
    }

    @objc private func showVacation() {
        if let window = vacationWindow, window.isVisible {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 550),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.minSize = NSSize(width: 450, height: 500)
        window.title = "Vacation"
        window.contentView = NSHostingView(rootView: VacationView()
            .environmentObject(timeManager)
            .environmentObject(settingsManager))
        window.center()
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        vacationWindow = window
    }

    @objc private func showExport() {
        if let window = exportWindow, window.isVisible {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 450, height: 350),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Export"
        window.contentView = NSHostingView(rootView: ExportView()
            .environmentObject(timeManager)
            .environmentObject(settingsManager))
        window.center()
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        exportWindow = window
    }

    @objc private func showSettings() {
        if let window = settingsWindow, window.isVisible {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 350),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Settings"
        window.contentView = NSHostingView(rootView: SettingsView()
            .environmentObject(timeManager)
            .environmentObject(settingsManager))
        window.center()
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow = window
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
