# Holiday Alarm · iOS 26+

English · [简体中文](README.zh-Hans.md) · [繁體中文](README.zh-Hant.md)

A local-first SwiftUI alarm app powered by AlarmKit. It does not keep the app alive in the background or substitute notification sounds for system alarms.

## Features

- Editable alarms with weekly schedules, multiple holiday regions and manual work/off overrides. Priority: manual override → regional holiday/make-up workday → weekly schedule. Any selected region’s holiday takes precedence.
- Configurable **1–60 minute snooze, default 9**. Existing saved alarms migrate to 9 minutes. Changes apply to subsequent alarms without interrupting an active snooze.
- Work/Off month calendar with horizontal swipe navigation, today highlight, manual markers and last-confirmed system-alarm dots. Preview a regional template or an actual alarm’s rules.
- Offline 2025–2027 data: mainland China including make-up workdays, Hong Kong general holidays, US nationwide public holidays, Germany and Bavaria examples. Sources are linked in Settings.
- Small, medium and large Home Screen widgets: next confirmed alarm and days until the next holiday. Lock Screen/Dynamic Island UI during system-managed snooze countdowns.
- MP3/FLAC/M4A/WAV import where supported by the system decoder; Voice Memos can be saved to Files and imported. In-app microphone recording up to 5 minutes.
- Visual waveform trimming with draggable handles, start/duration controls and selection preview, up to 30 seconds. AVAssetExportSession trims audio; the app converts it to PCM CAF. No FFmpeg dependency.
- Simplified Chinese, Traditional Chinese and English UI, widget/Live Activity strings, errors and permission descriptions. User-entered names are preserved, not translated.

## Audio and sharing

Finished CAF files are stored in the App Group `Sounds` directory. A copy is maintained in the app’s `Library/Sounds` because AlarmKit’s named sound lookup uses the app bundle or that system-supported directory, not arbitrary App Group paths. Old private-container sounds migrate lazily without changing IDs.

Only import audio you are entitled to use. Apple Music subscription tracks and other DRM-protected audio are unsupported. Unsupported/corrupt formats produce an error. Audio stays on device. Recording stops when backgrounded or interrupted; cancellation removes temporary files.

## Layout

- `MGHolidayAlarm/App`: app entry, navigation and lifecycle.
- `Features/Alarms`, `Calendar`, `Ringtones`, `Settings`: independent UI features.
- `Core/Alarm`: persistence, AlarmKit scheduling and reconciliation.
- `Core/Audio`: waveform analysis, trimming/export and recording lifecycle.
- `Shared/Models`, `Services`, `BundledData`, `Alarms`, `Widgets`: domain rules, offline resources and extension contracts.
- `Resources/Localization`: localization helpers and the app String Catalog; `Resources/*.lproj`: localized permission descriptions.
- `AlarmWidget/Overview`, `LiveActivity`, `Shared`, `Resources`: widget and activity target.
- `MGHolidayAlarmTests/Domain`, `Integration`: rule, migration, localization and real audio-export tests.
- `MGHolidayAlarmUITests/Flows`: separate launches in all three languages, snooze selection, calendar swipes and audio entry points.

The extension uses relative symlinks to the canonical shared Swift sources, including the localization helper. Both targets’ String Catalogs are generated from the same translation definitions in `Scripts/build_localizations.py`. Preserve symlinks when copying the repository. No existing target was recreated just to reorganize folders.

## Build, resources and localization

Open `MGHolidayAlarm.xcodeproj`, select the app scheme and an iOS 26+ destination. Both app and widget require the App Group `group.com.chiefsecurities.mgholidayalarm`; device builds need a matching team, registered group and provisioning profiles. Recording and system alarms request separate permissions.

- `python3 Scripts/build_localizations.py`: regenerate the reviewed three-language String Catalog and localized InfoPlist strings. The in-app language preference controls UI and widgets; iOS controls permission prompts and the Home Screen name.
- `python3 Scripts/bundle_holidays.py`: refresh `MGHolidayAlarm/Shared/BundledData/holidays.json`; review source notices before release. New Hong Kong tables require manual verification.
- `swift Scripts/generate_app_icon.swift`: regenerate the three icon appearances.

Run the app scheme’s tests in Xcode. Tests check translation-key/format parity, explicit language bundles, old JSON migration, custom snooze fingerprints, cancellation and waveform behavior, and actual shared CAF/system-copy export. UI tests retain language-specific calendar screenshots.

## Personalization and releases

Settings supports Simplified Chinese (default), Traditional Chinese and English, plus System (default), Light and Dark appearance. Choices persist between launches. Appearance applies to the app; widgets use their own system-managed appearance.

Pushed `v*` tags trigger `.github/workflows/release.yml`: release script checks (no iOS unit or UI tests) → unsigned IPA → artifact upload and GitHub Release → next-version commit. Tags must match `Config/Version.xcconfig` and point to a commit on the default branch. Successful releases advance the patch and build, e.g. `1.2.3 (42) → 1.2.4 (43)`; the IPA keeps the tagged version. Failed packaging does not increment; retries cannot increment twice. No TestFlight upload or review submission occurs.

On each app open, the app checks for holiday updates for the current year and starts checking the next year in November. Offline data remains available when a source is unavailable.

No Apple Developer account, certificate, provisioning profile or signing secret is required for packaging. The unsigned IPA cannot be installed directly on a standard iPhone or submitted to TestFlight/App Store. The Actions bot still needs write access to the default branch. See [release setup](Docs/Releasing.md).

CI explicitly loads `Config/Version.xcconfig`, the release version source. Direct Xcode GUI builds still use existing target version values unless this file is configured as the app/widget base configuration and version overrides are removed. Matching local CLI builds must pass `-xcconfig Config/Version.xcconfig`. Pull the automatic version commit before tagging the next release.

## Important limits

1. Holiday rules expand into one-shot system alarms, **not an unlimited repeating holiday schedule**. The app scans 180 days for repeating alarms and budgets up to 360 occurrences, prioritizing each enabled alarm’s next occurrence. Up to 8 alarms can be saved. Open the app before each queue runs out. Background execution and replenishment after force quit are not guaranteed.
2. Widgets show last-confirmed information; the system controls refresh timing. They cannot replenish alarms. Time-zone changes, missing years, stale snapshots and exhausted queues require opening the app. Live Activities appear during snooze, not continuously for days before an alarm.
3. Missing holiday years are not guessed. Hong Kong general holidays differ from statutory holidays; US state-specific differences and all of Europe are not covered. Follow official announcements and employer rules.
4. Fixed dates do not automatically reinterpret travel time zones. Open the app after date/time-zone/DST changes. Partial scheduling failures must be checked and resynced; an enabled toggle is not proof of successful scheduling.
5. No purchases, background refresh, volume fade-in or bundled licensed music. The 30-second clip limit is an app policy, not a universal AlarmKit limit.
6. Simulator tests do not guarantee ringing reliability or App Store approval. Test actual ringing, custom sounds, lock screen, silent/focus modes, force quit, restart/first unlock, snooze/stop, microphone denial/interruption and App Group signing on a real device.

Data sources: [holiday-cn](https://github.com/NateScarlet/holiday-cn), [GovHK](https://www.gov.hk/en/about/abouthk/holiday/), [Nager.Date](https://date.nager.at/).

Historical first-version notes are retained in `Docs/Archive`; this README and its two translations describe the current implementation.