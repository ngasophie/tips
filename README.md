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

- `CountedKit/`: `CountedCore`, pure logic (tip-out rules, shift maths, summaries, insights, pace, year report, CSV, sync merge, widget snapshot).
- `App/`: SwiftUI screens, subscriptions (`ProStore`, RevenueCat with StoreKit 2 fallback), reminders, PDF report, iCloud sync (`CloudSync`).
- `Widget/`: WidgetKit extension (data shared through the App Group file `widget.json`).
- `Localization/` and `Tools/l10n.py`: string-catalog pipeline (extract, translate, apply, check, merge).
- `Tools/make_icon.swift`: draws the 1024 px app icon.

## Languages

14: en, es, pt-BR, fr, de, it, nl, sv, da, nb, fi, ja, ko, vi. Translations were produced by a model and are not yet reviewed by native speakers.

## Free and Pro

Free: log shifts, one job, tip-out rules, week and month totals and chart, daily reminder.
Pro (subscription, no free trial): year-end PDF and CSV export, several jobs, insights, monthly goal and pace, CSV import, iCloud sync.

## Store setup (done 2026-12-12)

- Bundle `com.ngatrinh.counted`, widget `com.ngatrinh.counted.widgets`, App Group `group.com.ngatrinh.counted`.
- App Store Connect app 6846282325, subscription group "Counted Pro": `com.ngatrinh.counted.pro.yearly` ($17.99) and `com.ngatrinh.counted.pro.monthly` ($2.99), 174 countries (China mainland excluded), en-US names, no intro offer.
- RevenueCat project 5833af02, app appc8132fb00e; entitlement `counted_pro`; offering `default` with `$rc_annual` and `$rc_monthly`. SDK keys are in `project.yml` (Debug test key, Release App Store key).
- Build 1.0 (1) uploaded to TestFlight.

## Not done yet

- Subscription review screenshot, App Store screenshots, listing text and privacy answers for the 14 locales.
- Not tested on a real device: sandbox purchase, iCloud sync between two devices, widget, reminders, CSV file picker.
- RevenueCat App Store Connect API key (in-app purchase key) is not configured, so RevenueCat cannot import or verify products from the store.
- Check the tip-tax wording against IRS.gov/tippedoccupations before release; the app must never say who qualifies.
- Trademark check for the name "Counted".
