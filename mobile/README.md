# m1917

## Toolchain

Use Flutter **3.47.9 stable** (Dart **3.13.7**). The SDK constraints in
`pubspec.yaml` and the pinned SDK in `Dockerfile` match this version.

After upgrading the SDK, stop any existing `flutter run` session and restart it:

```sh
flutter --version
flutter pub get
flutter run
```

The web Docker build pins the official Flutter release tag independently of the
base image version, because published container tags can lag behind SDK releases.

The app keeps its existing CocoaPods native dependency setup. Swift Package
Manager is disabled for this project in `pubspec.yaml` so an SDK upgrade does not
also force a migration of the Firebase native packages.

If launch fails with `Failed to start Dart Development Service`, bypass DDS:

```sh
flutter run -d "iPhone 17 Pro" --no-dds
```

This connects directly to the Dart VM service; terminal hot reload (`r`) and hot
restart (`R`) remain available. The root VS Code launch configuration
`Mobile: iOS simulator` uses this workaround. The simulator ID in that
configuration is local to this Mac; change it when selecting another simulator.

## UI components

Application widgets use `material_ui` 1.9.0 with its standard light Material 3
color scheme and Lucide icons. There is no custom color seed or palette override.
Custom surfaces use the same standard color roles through `AppColors`.
Shared dropdowns, date/month pickers, choice sheets,
record detail sheets and lazy-loading footers live in `lib/core/widgets/`.
Record lists append the next 25 records when scrolling near the bottom. Search,
filters and sorting reset the list; a failed next page keeps loaded records and
offers an inline retry. Attendance polling refreshes all currently loaded pages.

Collections whose endpoints return a full response use `LazyRecordList` or
`SliverList.builder` to construct rows near the viewport: worker directory,
documents, equipment, shifts, payments, notifications, conversations, calendar,
correction history and sessions. These screens have no page controls; lazy
rendering does not change their backend response format.

Typography uses locally bundled Roboto Flex with weights 100–900 and Cyrillic,
including Kazakh characters. The font and its SIL OFL license are in
`assets/fonts/roboto_flex/`; no runtime font download is required.

QR arrival/departure results display the object, scanning master's name and
object-local timestamps. Duration uses the server's `worked_minutes` field;
decimal hours remain supported for older responses. The administrator's summary
uses full filtered totals for scheduled, arrived, working, not-yet-arrived,
absent and finished workers, plus total working time. The master's summary is
compact. Russian and Kazakh duration labels are supported.

Render the scenario fixtures (no production data writes):

```sh
flutter test tool/capture_attendance_design_test.dart
```

The administrator overview reads `/admin/dashboard?days=7|30`; the executive overview
uses the same aggregation through `/boss/dashboard?days=7|30`, guarded by the
executive profit-read permission. Executive financial cards stay in place and
attendance-edit actions are not exposed. It shows QR
attendance duration, shift arrivals, approved work volume, per-day charts and
object totals. Tap or drag the daily chart, or use the day arrows, to inspect a
date. Totals cover the entire selected period rather than a page of records.
The reporting date window uses Moscow time and is shown explicitly in the UI.
Open shifts older than 24 hours are counted as requiring correction and excluded
from the report's duration. Missing days have zero values; failed requests show
an error instead of invented report values. This report contains no payroll or
company-finance data and requires the administrator's workday-management permission.

`MaterialUiCompatibilityBridge` in `lib/app/app.dart` supports legacy Material
widgets inside navigation and platform dependencies during the package migration.
Restart `flutter run` after changing UI packages; hot reload cannot replace the
widget library in an existing session.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
