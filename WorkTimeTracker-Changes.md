# WorkTimeTracker - Change Document for Claude Code

## Project Overview

A native macOS menu bar app for tracking working hours with automatic sleep/wake detection, German holiday support, multi-project tracking, and Excel export.

**Existing Code Location:** User has downloaded the initial version. It's an Xcode project with Swift/SwiftUI.

**Target:** macOS 13.0+ (Ventura), Swift 5, SwiftUI

---

## Bug Fixes Required

### 1. Settings Window Not Opening (Critical)

**Problem:** Current code uses `NSApp.sendAction(Selector(("showSettingsWindow:")), ...)` which doesn't work properly.

**Solution:** Use SwiftUI's native `SettingsLink` for macOS apps.

**Files to change:**
- `StatusBarController.swift` - Remove old settings action
- `WorkTimeTrackerApp.swift` - Ensure Settings scene is properly configured
- Consider using `NSPopover` with a settings button that uses `SettingsLink`, or open settings via `NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)` for macOS 13+

**Alternative approach:** Create a standalone NSWindow for settings instead of using the Settings scene, giving more control.

---

## New Features to Implement

### 2. Multi-Project Support

**Description:** Users can track time against different projects/clients and switch between them.

**Data Model Changes:**

```swift
// New model
struct Project: Codable, Identifiable, Hashable {
    let id: UUID
    var name: String
    var color: String // Hex color for UI distinction
    var isDefault: Bool
    
    init(name: String, color: String = "#007AFF", isDefault: Bool = false) {
        self.id = UUID()
        self.name = name
        self.color = color
        self.isDefault = isDefault
    }
}

// Update WorkSession to include project
struct WorkSession: Codable, Identifiable {
    let id: UUID
    let startTime: Date
    let endTime: Date
    let projectId: UUID  // NEW: Reference to project
    
    var durationSeconds: Int {
        return Int(endTime.timeIntervalSince(startTime))
    }
}
```

**SettingsManager Changes:**
```swift
@Published var projects: [Project] = [
    Project(name: "Default", isDefault: true)
]
@Published var currentProjectId: UUID?
```

**UI Changes:**
- Menu bar: Add "Project: [Name] ▶" submenu with project list
- Settings: Add "Projects" tab to add/edit/remove projects
- Statistics: Filter by project, show per-project breakdown

**Menu Structure:**
```
├─────────────────────────────────┤
│ 📁 Project: Clever PV        ▶ │
│    ├─ ✓ Clever PV               │
│    ├─ Chessorize                │
│    ├─ Personal                  │
│    └─ ──────────────            │
│    └─ Manage Projects...        │
├─────────────────────────────────┤
```

---

### 3. Vacation/Urlaub Tracking

**Description:** Mark days as vacation, excluded from overtime calculation like holidays.

**Data Model Changes:**

```swift
// Update WorkDay
struct WorkDay: Codable, Identifiable {
    let id: UUID
    let date: Date
    var sessions: [WorkSession]
    var isVacation: Bool  // Already exists, ensure it's used
    var note: String?
    
    var totalSeconds: Int { ... }
}

// Add to SettingsManager
@Published var annualVacationDays: Int = 30
```

**New View:** `VacationView.swift`
- Calendar view showing the month
- Click days to toggle vacation status
- Show: "Used: X of Y days | Remaining: Z"
- Color coding: Blue=Vacation, Orange=Holiday, Gray=Weekend

**Overtime Calculation Update:**
- In `TimeManager.calculateOvertimeSeconds()`: Skip days where `isVacation == true`

**Menu Addition:**
```
│ 📅 Vacation...                  │  ← Opens VacationView
```

---

### 4. Excel Export

**Description:** Export time tracking data to .xlsx file with daily breakdown and summaries.

**Dependency:** Add `xlsxwriter` Swift package or use a pure Swift solution.

**Recommended Package:** Use `CoreXLSX` for reading or implement simple XLSX generation using ZIP + XML (XLSX is a ZIP of XML files).

**Alternative:** Use CSV export as simpler first implementation, then upgrade to XLSX.

**For true XLSX, add Swift Package:**
```
https://github.com/CoreOffice/CoreXLSX (for reading)
```

For writing, consider generating CSV first (simpler) or building minimal XLSX manually.

**Export Dialog View:** `ExportView.swift`

```swift
struct ExportView: View {
    enum DateRangeOption {
        case thisMonth, lastMonth, custom
    }
    
    @State private var dateRange: DateRangeOption = .thisMonth
    @State private var customStartDate = Date()
    @State private var customEndDate = Date()
    @State private var selectedProjects: Set<UUID> = []
    @State private var includeAllProjects = true
    @State private var includeSummary = true
}
```

**Export Columns:**
| Date | Day | Project | Start | End | Duration | Break | Total Daily | Notes |
|------|-----|---------|-------|-----|----------|-------|-------------|-------|
| 04.12.2024 | Wednesday | Clever PV | 08:15 | 12:30 | 4:15 | | | |
| 04.12.2024 | Wednesday | Clever PV | 13:00 | 17:45 | 4:45 | 0:30 | 9:00 | |

**Summary Sheet (if XLSX):**
- Total hours per project
- Total hours per week
- Overtime balance
- Vacation days used

**Menu Addition:**
```
│ 📤 Export...                    │  ← Opens ExportView
```

---

## Settings Window Restructure

**Tabs:**
1. **General** - Region, Launch at Login, Notifications
2. **Work Hours** - Daily hours, Weekly hours, Start/End time
3. **Projects** - Add/Edit/Remove projects, Set default
4. **Holidays** - Show holidays for selected region (read-only info)

**Projects Tab UI:**
```
┌─────────────────────────────────────────────┐
│ Projects                                    │
├─────────────────────────────────────────────┤
│ ┌──────────────────────────────────────┐    │
│ │ Name            │ Default │ Actions  │    │
│ ├──────────────────────────────────────┤    │
│ │ Clever PV       │   ●     │  ✎  🗑  │    │
│ │ Chessorize      │   ○     │  ✎  🗑  │    │
│ │ Personal        │   ○     │  ✎  🗑  │    │
│ └──────────────────────────────────────┘    │
│                                             │
│ [+ Add Project]                             │
│                                             │
│ ⓘ The default project is auto-selected     │
│   when starting a new session.              │
└─────────────────────────────────────────────┘
```

---

## Updated File Structure

```
WorkTimeTracker/
├── WorkTimeTrackerApp.swift      # Update Settings scene
├── StatusBarController.swift     # Add project submenu, vacation, export
├── TimeManager.swift             # Add project support to sessions
├── SettingsManager.swift         # Add projects array, vacation days
├── SettingsView.swift            # Restructure with tabs, add Projects tab
├── SleepWakeObserver.swift       # No changes needed
├── HolidayManager.swift          # No changes needed
├── NotificationManager.swift     # No changes needed
├── StatisticsView.swift          # Add project filter
├── VacationView.swift            # NEW: Vacation calendar
├── ExportView.swift              # NEW: Export dialog
├── ExportManager.swift           # NEW: CSV/XLSX generation
├── Models/
│   ├── Project.swift             # NEW: Project model
│   ├── WorkSession.swift         # Extract & update with projectId
│   └── WorkDay.swift             # Extract from TimeManager
└── Assets.xcassets/
```

---

## Implementation Order (Suggested)

1. **Fix Settings bug** - Get settings window opening properly
2. **Restructure data models** - Extract into separate files, add Project
3. **Implement Projects** - Model, SettingsManager, menu submenu
4. **Update TimeManager** - Sessions with projectId, update statistics
5. **Implement Vacation** - VacationView, calendar toggle, overtime exclusion
6. **Implement Export** - Start with CSV, upgrade to XLSX if time permits
7. **Testing & Polish** - Test all flows, fix edge cases

---

## Technical Notes

### Settings Window Fix Options

**Option A: Use SettingsLink in a SwiftUI view inside NSPopover**
```swift
// In a SwiftUI view shown via NSPopover
SettingsLink {
    Label("Settings...", systemImage: "gear")
}
```

**Option B: Direct window opening (macOS 13+)**
```swift
@objc private func showSettings() {
    NSApp.activate(ignoringOtherApps: true)
    if #available(macOS 14, *) {
        NSApp.mainMenu?.item(withTitle: "WorkTimeTracker")?.submenu?.item(withTitle: "Settings…")?.performAction()
    } else {
        NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
    }
}
```

**Option C: Create custom NSWindow for settings (most reliable)**
```swift
@objc private func showSettings() {
    let window = NSWindow(...)
    window.contentView = NSHostingView(rootView: SettingsView().environmentObject(...))
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
}
```

### Excel/CSV Export

For CSV (simpler, works everywhere):
```swift
func exportToCSV(workDays: [WorkDay], projects: [Project]) -> String {
    var csv = "Date,Day,Project,Start,End,Duration,Notes\n"
    // ... build rows
    return csv
}
```

For XLSX, the file is a ZIP containing XML files. Can be built manually or use a library.

---

## User Preferences Summary

- Working hours: 08:00 - 17:00 (configurable)
- Daily target: 8 hours (configurable)
- Region: Bavaria (DE-BY) with all regional holidays
- Vacation: 30 days annually (configurable)
- Overtime reminder: Yes, after 17:00
- Wake resume: Show popup asking to resume

---

## Questions for Implementation

1. For projects: Should switching projects while timer is running automatically stop the current session and start a new one for the new project? Or disallow switching while running?

2. For export filename: Auto-generate like `WorkTime_2024-12_CleverPV.xlsx` or let user choose?

3. For vacation: Allow half-days (morning/afternoon only)?

---

## End of Document

Hand this document to Claude Code along with the existing project files. Start with the Settings bug fix, then proceed through the implementation order.
