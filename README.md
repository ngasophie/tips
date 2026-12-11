# Counted: Tip & Income Log

iOS app (SwiftUI, iOS 17+, Swift 6) for tipped workers: close out a shift in seconds, see take-home tips and
effective hourly pay by week and month, and get a year-end tip report. Working name; not yet checked for trademarks.

Design canvas: https://claude.ai/artifact/8iubwz9uvKkbimwfG59LCm

## Build

```
brew install xcodegen
xcodegen generate
open Counted.xcodeproj
cd CountedKit && swift test      # logic tests, no simulator needed
```

Debug launch arguments: `-demo` (sample data), `-empty`, `-pro`, `-fakeprices`, `-tab N` (0 week, 1 month, 2 insights, 3 year),
`-paywall`, `-log`, `-settings`. `-demo` and `-empty` use their own data file, so they never touch real data.

## Layout

- `CountedKit/`: `CountedCore`, pure logic (tip-out rules, shift maths, summaries, insights, pace, year report, CSV).
- `App/`: SwiftUI screens, StoreKit 2 subscriptions (`ProStore`), reminders, PDF report.
- `Tools/make_icon.swift`: draws the 1024 px app icon.

## Free and Pro

Free: log shifts, one job, tip-out rules, week and month totals and chart, daily reminder.
Pro (subscription, no free trial): year-end PDF and CSV export, several jobs, insights, monthly goal and pace, CSV import.
Product IDs: `com.ngatrinh.counted.pro.yearly` (target $17.99) and `com.ngatrinh.counted.pro.monthly` (target $2.99).

## Not done yet

- App Store Connect record, subscription group with both products and their localizations, screenshots, listing text, privacy answers.
- Localization (Vietnamese, Spanish): all strings are English literals today.
- Widget, iCloud sync and dark theme (on the design canvas or backlog, not built; the paywall only lists what exists).
- Check the tip-tax wording against IRS.gov/tippedoccupations before release; the app must never say who qualifies.
- Competitor pricing was not checked; ServerLife, TipTracker and Just The Tips (which already has Vietnamese and Spanish) are free.
- Trademark check for the name "Counted".
