import SwiftUI

@main
struct WorkTimeTrackerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        Settings {
            SettingsView()
                .environmentObject(appDelegate.timeManager)
                .environmentObject(appDelegate.settingsManager)
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    var statusBarController: StatusBarController?
    let timeManager = TimeManager()
    let settingsManager = SettingsManager()
    var sleepWakeObserver: SleepWakeObserver?
    var notificationManager: NotificationManager?
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide dock icon - menu bar app only
        NSApp.setActivationPolicy(.accessory)
        
        // Initialize managers
        timeManager.settingsManager = settingsManager
        
        // Setup status bar
        statusBarController = StatusBarController(timeManager: timeManager, settingsManager: settingsManager)
        
        // Setup sleep/wake observer for auto-pause on sleep and screen lock
        sleepWakeObserver = SleepWakeObserver(timeManager: timeManager)
        
        // Setup notifications
        notificationManager = NotificationManager(timeManager: timeManager, settingsManager: settingsManager)
        notificationManager?.requestPermission()
        
        // Load today's data
        timeManager.loadTodayData()
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        // Auto-pause when app quits
        if timeManager.isRunning {
            timeManager.pause()
        }
        timeManager.saveData()
    }
}
