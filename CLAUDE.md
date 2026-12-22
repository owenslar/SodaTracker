# SodaTracker

iPhone app (iOS 26+) for logging Diet Coke. SwiftUI, SwiftData, Swift Charts, WidgetKit. No third-party dependencies, no backend.

## Layout
- `Shared/`: model, database, theme. Compiled into both the app and the widget.
- `SodaTracker/`: app screens, `SodaStats` (all stats math, pure), `CSVExport`.
- `SodaWidget/`: Home Screen widget and its log-a-can intent.
- `Config/`: entitlements and the widget Info.plist.
- Folders are Xcode synchronized groups: new files join their target automatically, so don't edit `project.pbxproj` for them.

## Rules
- Stats work on `DrinkRecord` snapshots, never on `DrinkEntry`. Add a test in `SodaStatsTests` for each new stat.
- Use `wallDate` for days and hours, `date` for elapsed time.
- `hasTime == false` means only the day is known. Time-of-day stats must use timed drinks only.
- `ContainerType` raw values and `DrinkEntry` property names are persisted: don't rename them. New properties need defaults.
- Save through `Store.save(_:)` so the widget refreshes.
- The App Group ID appears in `Store.swift` and both entitlements files; keep them the same.
- No Coca-Cola logos or artwork.

## Test
`xcodebuild test -project SodaTracker.xcodeproj -scheme SodaTracker -destination 'platform=iOS Simulator,name=iPhone 18 Pro'`

Debug launch arguments: `-inMemoryStore YES`, `-sampleData YES`.
