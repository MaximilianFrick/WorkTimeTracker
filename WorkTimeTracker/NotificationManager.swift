import Foundation
import UserNotifications
import AppKit

class NotificationManager: NSObject {
    private let timeManager: TimeManager
    private let settingsManager: SettingsManager
    private var overtimeCheckTimer: Timer?
    private var hasShownTodayReminder = false
    
    init(timeManager: TimeManager, settingsManager: SettingsManager) {
        self.timeManager = timeManager
        self.settingsManager = settingsManager
        super.init()
        
        setupOvertimeCheck()
    }
    
    func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if granted {
                print("Notification permission granted")
            } else if let error = error {
                print("Notification permission error: \(error)")
            }
        }
        
        UNUserNotificationCenter.current().delegate = self
    }
    
    private func setupOvertimeCheck() {
        // Check every minute if we should show overtime reminder
        overtimeCheckTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            self?.checkOvertimeReminder()
        }
    }
    
    private func checkOvertimeReminder() {
        guard settingsManager.showOvertimeReminder else { return }
        guard timeManager.isRunning else { return }
        guard !hasShownTodayReminder else { return }
        
        let calendar = Calendar.current
        let now = Date()
        let hour = calendar.component(.hour, from: now)
        let minute = calendar.component(.minute, from: now)
        
        // Check if we're past the work end hour
        if hour > settingsManager.workEndHour || (hour == settingsManager.workEndHour && minute >= 0) {
            showOvertimeReminder()
            hasShownTodayReminder = true
        }
        
        // Reset reminder flag at midnight
        if hour == 0 && minute < 1 {
            hasShownTodayReminder = false
        }
    }
    
    private func showOvertimeReminder() {
        let todaySeconds = timeManager.todayTotalSeconds
        let hours = todaySeconds / 3600
        let minutes = (todaySeconds % 3600) / 60
        
        let content = UNMutableNotificationContent()
        content.title = "Feierabend! 🎉"
        content.body = "Es ist \(settingsManager.workEndHour):00 Uhr. Du hast heute \(hours)h \(minutes)m gearbeitet. Zeit für Feierabend!"
        content.sound = .default
        content.categoryIdentifier = "OVERTIME_REMINDER"
        
        let request = UNNotificationRequest(
            identifier: "overtime-reminder-\(Date())",
            content: content,
            trigger: nil // Show immediately
        )
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("Error showing notification: \(error)")
            }
        }
    }
    
    func showDailySummary() {
        let todaySeconds = timeManager.todayTotalSeconds
        let hours = todaySeconds / 3600
        let minutes = (todaySeconds % 3600) / 60

        // Use weekly hours / 5 for accuracy
        let expectedSeconds = Int(settingsManager.expectedDailyHoursFromWeekly * 3600)
        let overtimeSeconds = todaySeconds - expectedSeconds
        let isOvertime = overtimeSeconds > 0
        
        let overtimeHours = abs(overtimeSeconds) / 3600
        let overtimeMinutes = (abs(overtimeSeconds) % 3600) / 60
        
        let content = UNMutableNotificationContent()
        content.title = "Tagesübersicht"
        
        if isOvertime {
            content.body = "Heute gearbeitet: \(hours)h \(minutes)m (+\(overtimeHours)h \(overtimeMinutes)m Überstunden)"
        } else {
            content.body = "Heute gearbeitet: \(hours)h \(minutes)m (\(overtimeHours)h \(overtimeMinutes)m unter Soll)"
        }
        
        content.sound = .default
        
        let request = UNNotificationRequest(
            identifier: "daily-summary-\(Date())",
            content: content,
            trigger: nil
        )
        
        UNUserNotificationCenter.current().add(request)
    }
    
    deinit {
        overtimeCheckTimer?.invalidate()
    }
}

extension NotificationManager: UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        // Show notification even when app is in foreground
        completionHandler([.banner, .sound])
    }
    
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        // Handle notification tap if needed
        completionHandler()
    }
}
