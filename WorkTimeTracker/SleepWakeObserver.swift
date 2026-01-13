import AppKit
import Foundation

class SleepWakeObserver {
    private let timeManager: TimeManager
    private var wasRunningBeforeSleep = false
    private var pausedAt: Date?

    init(timeManager: TimeManager) {
        self.timeManager = timeManager
        setupObservers()
    }

    private func setupObservers() {
        let workspaceCenter = NSWorkspace.shared.notificationCenter

        // Mac going to sleep
        workspaceCenter.addObserver(
            self,
            selector: #selector(handleSleep),
            name: NSWorkspace.willSleepNotification,
            object: nil
        )

        // Mac waking up
        workspaceCenter.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )

        // Screen lock/unlock via DistributedNotificationCenter
        let distributedCenter = DistributedNotificationCenter.default()

        distributedCenter.addObserver(
            self,
            selector: #selector(handleScreenLock),
            name: NSNotification.Name("com.apple.screenIsLocked"),
            object: nil
        )

        distributedCenter.addObserver(
            self,
            selector: #selector(handleScreenUnlock),
            name: NSNotification.Name("com.apple.screenIsUnlocked"),
            object: nil
        )
    }
    
    @objc private func handleSleep() {
        pauseIfRunning(reason: "sleep")
    }

    @objc private func handleWake() {
        showResumeDialogIfNeeded(delay: 1.0)
    }

    @objc private func handleScreenLock() {
        pauseIfRunning(reason: "screen lock")
    }

    @objc private func handleScreenUnlock() {
        showResumeDialogIfNeeded(delay: 0.5)
    }

    private func pauseIfRunning(reason: String) {
        if timeManager.isRunning {
            wasRunningBeforeSleep = true
            pausedAt = Date()
            timeManager.pause()
            #if DEBUG
            print("Timer auto-paused due to \(reason)")
            #endif
        }
    }

    private func showResumeDialogIfNeeded(delay: Double) {
        guard wasRunningBeforeSleep else { return }

        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.showResumeDialog()
        }
    }
    
    private func showResumeDialog() {
        let todaySeconds = timeManager.todayTotalSeconds
        let hours = todaySeconds / 3600
        let minutes = (todaySeconds % 3600) / 60
        let timeWorked = String(format: "%dh %dm", hours, minutes)

        // Calculate away time
        var awayText = ""
        if let paused = pausedAt {
            let awaySeconds = Int(Date().timeIntervalSince(paused))
            let awayHours = awaySeconds / 3600
            let awayMinutes = (awaySeconds % 3600) / 60
            if awayHours > 0 {
                awayText = "\nYou were away for \(awayHours)h \(awayMinutes)m"
            } else {
                awayText = "\nYou were away for \(awayMinutes) minutes"
            }
        }

        let alert = NSAlert()
        alert.messageText = "Resume Work Session?"
        alert.informativeText = "Your timer was paused automatically.\(awayText)\n\nTime worked today: \(timeWorked)\n\nWould you like to continue tracking?"
        alert.alertStyle = .informational

        alert.addButton(withTitle: "Resume")
        alert.addButton(withTitle: "Stay Paused")

        // Add icon
        if let appIcon = NSImage(named: NSImage.applicationIconName) {
            alert.icon = appIcon
        }

        // Bring app to front
        NSApp.activate(ignoringOtherApps: true)

        let response = alert.runModal()

        if response == .alertFirstButtonReturn {
            timeManager.start()
            #if DEBUG
            print("Timer resumed by user")
            #endif
        }

        // Reset state
        wasRunningBeforeSleep = false
        pausedAt = nil
    }
    
    deinit {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        DistributedNotificationCenter.default().removeObserver(self)
    }
}
