# WorkTimeTracker - Project Context

## Overview

Native macOS menu bar app for tracking working hours with:
- Automatic sleep/wake detection
- German holiday support (all 16 states)
- Overtime calculation and reminders
- Statistics view

**Target:** macOS 13.0+ (Ventura), Swift 5, SwiftUI

## Project Structure

```
WorkTimeTracker/
├── WorkTimeTrackerApp.swift      # @main App + AppDelegate
├── StatusBarController.swift     # Menu bar UI, project submenu, actions
├── TimeManager.swift             # Main + project timer, data persistence
├── SettingsManager.swift         # UserDefaults, project management
├── SettingsView.swift            # Settings UI (4 tabs: General, Work Hours, Projects, Holidays)
├── StatisticsView.swift          # Monthly stats, project filter, project breakdown
├── VacationView.swift            # Calendar view, half-day support
├── ExportView.swift              # Export dialog with date range & project selection
├── ExportManager.swift           # CSV export generation
├── HolidayManager.swift          # German holidays by region
├── SleepWakeObserver.swift       # Sleep/wake auto-pause/resume
├── NotificationManager.swift     # Overtime reminders
├── Models/
│   ├── Project.swift             # Project model with color
│   ├── WorkSession.swift         # Session with optional projectId
│   ├── WorkDay.swift             # Day with VacationType enum
│   └── MonthlyStats.swift        # Stats including vacation, ProjectStats
└── Assets.xcassets/
```

## Data Models (in Models/)

```swift
// Project.swift
struct Project: Codable, Identifiable, Hashable
  - id: UUID
  - name: String
  - color: String (hex)
  - isDefault: Bool

// WorkSession.swift
struct WorkSession: Codable, Identifiable
  - id: UUID
  - startTime: Date
  - endTime: Date
  - projectId: UUID? (for project tracking)
  - durationSeconds: Int (computed)

// WorkDay.swift
enum VacationType: String, Codable
  - none, fullDay, morning, afternoon

struct WorkDay: Codable, Identifiable
  - id: UUID
  - date: Date
  - sessions: [WorkSession]
  - vacationType: VacationType
  - note: String?
  - totalSeconds: Int (computed)
  - totalSeconds(for projectId:) -> Int

// MonthlyStats.swift
struct MonthlyStats
  - month: Date
  - totalWorkedSeconds: Int
  - totalExpectedSeconds: Int
  - workDays: Int
  - vacationDays: Int
  - halfVacationDays: Int
  - overtimeSeconds: Int (computed)

struct ProjectStats
  - project: Project
  - totalSeconds: Int
  - sessionCount: Int
```

## Data Storage

- Location: `~/Library/Application Support/WorkTimeTracker/workdays.json`
- Format: JSON with ISO8601 dates
- Managed by: `DataStore` class in TimeManager.swift

## Current State

**All Features Implemented:**
- Start/pause/stop time tracking (main timer)
- Project timer (parallel, independent tracking per client)
- Menu bar display with live timer and project submenu
- German holidays (national + regional for all 16 states)
- Sleep/wake detection with resume dialog
- Statistics view with project filter and breakdown
- Vacation view with calendar and half-day support
- Export to CSV with date range and project selection
- Settings window with 4 tabs (General, Work Hours, Projects, Holidays)
- Overtime notifications
- Settings persistence (UserDefaults + JSON for projects)

**Menu Structure:**
```
├─ 00:00:00 (timer)
├─ Start/Pause
├─ Stop Session
├─ Project: [Name] ▶ (submenu with projects)
├─ Project Time: Xh Xm (when active)
├─ Today: Xh Xm
├─ This Week: Xh Xm
├─ Overtime: +/-Xh Xm
├─ Statistics...
├─ Vacation...
├─ Export...
├─ Settings...
└─ Quit
```

## Design Decisions

### Project Tracking Model

**Two-timer system:**
- **Main timer**: Tracks total working hours (8h target, overtime calculation)
- **Project timer**: Optional parallel timer for client-specific tracking

**Behavior:**
- Main timer runs independently, always tracks total work time
- Project timer can start/stop while main timer keeps running
- Project time is for reporting/billing, doesn't affect overtime calculation
- Untracked time = Main timer - Sum of project timers (lunch, admin, etc.)

**Example:**
```
08:00 - Start main timer
09:00 - Start "Client A" timer (main still running)
12:00 - Stop "Client A" (3h), start "Client B"
17:00 - Stop everything

Result: Total 9h | Client A: 3h | Client B: 5h | Untracked: 1h
```

### Vacation Tracking

- Half-days supported (morning/afternoon)
- Personal vacation days trackable (annual allowance)
- Christmas Eve (24.12) and New Year's Eve (31.12) as half-days (auto-detect)
- Vacation days excluded from overtime calculation

### Export

- Auto-generated filename: `WorkTime_2024-12_CleverPV.xlsx`
- User can still modify via save dialog

## Code Conventions

- Swift 5 with SwiftUI for views
- Combine for reactive bindings (@Published, sink)
- AppKit for menu bar (NSStatusBar, NSMenu)
- No external dependencies currently
- German locale for date formatting (de_DE)

## Key Classes

| Class | Responsibility |
|-------|----------------|
| `AppDelegate` | App lifecycle, manager initialization |
| `StatusBarController` | Menu bar icon, menu items, project submenu, actions |
| `TimeManager` | Main + project timer, session management, vacation, persistence |
| `SettingsManager` | User preferences, project CRUD operations |
| `HolidayManager` | Holiday calculation (singleton) |
| `SleepWakeObserver` | NSWorkspace notifications for sleep/wake |
| `NotificationManager` | UNUserNotificationCenter for reminders |
| `ExportManager` | CSV generation and file save dialog |

## Build & Run

Open `WorkTimeTracker.xcodeproj` in Xcode and run (Cmd+R).

No external dependencies - pure Apple frameworks:
- SwiftUI
- AppKit
- Combine
- UserNotifications
- Foundation

## Notes

- App runs as menu bar only (NSApp.setActivationPolicy(.accessory))
- Timer auto-pauses on sleep/screen lock
- Resume dialog shown on wake if timer was running
- Overtime reminder shown once per day after work end hour
