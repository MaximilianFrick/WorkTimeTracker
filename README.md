# WorkTimeTracker

A native macOS menu bar app for tracking your working hours with automatic sleep/wake detection and German holiday support.

## Features

- **Menu Bar Timer**: Always visible in your menu bar showing elapsed time
- **One-Click Control**: Start/Pause/Stop with a single click
- **Auto-Pause on Sleep**: Automatically pauses when your Mac sleeps or screen locks
- **Resume Prompt**: When waking up, asks if you want to resume your work session
- **German Holidays**: Supports all 16 German states (Bundesländer) with correct public holidays
- **Overtime Tracking**: Calculates overtime based on your expected work hours
- **Work Boundaries**: Get reminded when working past your end time (default: 17:00)
- **Statistics View**: See daily, weekly, and monthly summaries
- **Local Data Storage**: Your data stays on your Mac

## Default Settings

- **Region**: Bavaria (Bayern) - includes Heilige Drei Könige, Fronleichnam, Mariä Himmelfahrt, Allerheiligen
- **Expected Daily Hours**: 8 hours
- **Expected Weekly Hours**: 40 hours
- **Work Hours**: 08:00 - 17:00
- **Overtime Reminder**: Enabled (notifies after 17:00)

## Installation

1. Open `WorkTimeTracker.xcodeproj` in Xcode
2. Select your Development Team in Signing & Capabilities (or disable signing for local use)
3. Build and Run (⌘R)
4. The app will appear in your menu bar

## Usage

### Starting Your Day
1. Click the timer icon in the menu bar
2. Click "▶️ Start" to begin tracking

### Taking Breaks
- Simply close your MacBook lid or lock your screen
- The timer will automatically pause
- When you return, you'll be asked if you want to resume

### Ending Your Day
- Click "⏹ Stop Session" to end tracking
- View your daily summary in the dropdown menu

### Viewing Statistics
- Click "📊 Statistics..." to see detailed breakdowns
- Navigate between months to see historical data

## Data Storage

All data is stored locally at:
```
~/Library/Application Support/WorkTimeTracker/workdays.json
```

## Bavaria Holidays 2024/2025

The app automatically excludes these holidays from overtime calculations:
- Neujahr (Jan 1)
- Heilige Drei Könige (Jan 6)
- Karfreitag (Good Friday)
- Ostermontag (Easter Monday)
- Tag der Arbeit (May 1)
- Christi Himmelfahrt (Ascension)
- Pfingstmontag (Whit Monday)
- Fronleichnam (Corpus Christi)
- Mariä Himmelfahrt (Aug 15)
- Tag der Deutschen Einheit (Oct 3)
- Allerheiligen (Nov 1)
- 1. & 2. Weihnachtstag (Dec 25-26)

## Requirements

- macOS 13.0 (Ventura) or later
- Xcode 15.0 or later (for building)

## License

MIT License - Feel free to modify and use as you like!
