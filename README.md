# Task Manager App

Cross-platform Flutter timeline planner for Windows, macOS, Linux, Android, iOS, and Web. The app is built as a visual calendar scheduler first, not a plain task list: the same task dataset is rendered across `Hours`, `Day`, `Week`, `Month`, and `Year` timeline scales.

## What is implemented

- Dark, reference-led planner UI with a single calendar workspace.
- Top navigation bar with period label, previous/next controls, `Today`, and a view switcher for `Hours / Day / Week / Month / Year`.
- Scrollable timeline grid with synchronized header/body horizontal scrolling.
- Task cards layered above the grid with priority accents, recurrence badge, source labeling, and current-time red marker.
- Create tasks by clicking/tapping empty timeline space.
- Edit and delete tasks from the task dialog.
- Drag task cards to move them in time.
- Resize tasks from both edges to change duration.
- Recurring rules for hourly, daily, weekly, monthly, and yearly events.
- Offline-first local persistence for tasks and sync source state.
- Provider architecture for Google Calendar, Apple Calendar, and Outlook Calendar.
- Backup abstraction layer for future Google Drive and iCloud backup/export work.

## Architecture

The project uses a feature-first structure:

```text
lib/
  app/
  core/
  features/
    backup/
    calendar/
      data/
      domain/
      presentation/
```

### Stack

- State management: `flutter_riverpod`
- Routing: `go_router`
- Local storage: `drift`
- Lightweight UI preference storage: `shared_preferences`

### Why Drift

`Drift` was chosen over Hive/Isar because this product needs predictable structured persistence for:

- tasks and long-lived event metadata
- recurrence payloads
- sync source state
- future migrations as the calendar model evolves
- cross-platform storage support, including Web

The current implementation stores task/event records and sync source metadata in Drift, while lightweight viewport preferences are saved in `shared_preferences`.

### Data model

The main calendar entity includes:

- `id`
- `title`
- `description`
- `startDateTime`
- `endDateTime`
- `isAllDay`
- `priority`
- `recurrenceRule`
- `sourceType`
- `externalEventId`
- `createdAt`
- `updatedAt`
- optional `colorValue`

Recurring rules are stored as extensible structured JSON with:

- `frequency`
- `interval`
- `until`
- `count`
- `byWeekday`
- `byMonthDay`
- `timezone`

Occurrences are expanded only for the currently visible range.

## Calendar sync architecture

The provider contract is defined in [`calendar_sync_provider.dart`](lib/features/calendar/domain/repositories/calendar_sync_provider.dart). Each provider can:

- expose availability and connection status
- import remote events for a visible range
- upsert externally backed events
- delete externally backed events

Current status:

- Google Calendar: config-gated provider scaffold
- Outlook Calendar: config-gated provider scaffold
- Apple Calendar: platform-aware provider scaffold with explicit TODOs for EventKit/native bridge work on iOS/macOS

The UI exposes a source sheet where sources can be enabled/disabled independently and a manual `Sync now` action can be triggered. Local storage remains the primary source of truth for the current app version.

## Future backup architecture

Backup is intentionally separated from calendar sync. The backup contracts live under `features/backup` and are ready for later Google Drive or iCloud export/restore work without coupling cloud backup to the main event repository.

## Running the app

1. Install Flutter `3.32.2` or compatible stable SDK.
2. Fetch packages:

```bash
flutter pub get
```

3. Generate Drift code:

```bash
dart run build_runner build --delete-conflicting-outputs
```

4. Run on your target platform:

```bash
flutter run -d macos
flutter run -d windows
flutter run -d linux
flutter run -d chrome
flutter run -d ios
flutter run -d android
```

## Optional sync configuration

The sync providers are disabled by default unless credentials are injected via `--dart-define`.

Available keys:

- `GOOGLE_CALENDAR_CLIENT_ID`
- `OUTLOOK_CALENDAR_CLIENT_ID`
- `GOOGLE_DRIVE_CLIENT_ID`

Example:

```bash
flutter run -d chrome --dart-define=GOOGLE_CALENDAR_CLIENT_ID=your-client-id
```

## Verification

```bash
flutter analyze
flutter test
```

## Notes

- Web persistence currently uses Drift's legacy `web.dart` backend for simplicity. It is isolated behind a small connection layer so it can be migrated to Drift Wasm later without touching the rest of the app architecture.
- Apple Calendar integration is intentionally left behind clear TODO comments where platform-native work is required.
- The app currently uses English UI copy but is initialized with Flutter localization delegates so string extraction can be added later.
