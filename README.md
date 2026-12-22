# Amdait (أمضيت)

An offline Android app for daily tasks, one-time tasks and long-term goals,
built with Flutter. No account, no server, no internet permission: everything
stays on the device.

## Structure

| Path | Responsibility |
| --- | --- |
| `lib/domain` | Pure rules: calendar days, recurrence, streaks, the daily board |
| `lib/data` | SQLite schema and migrations, repositories, JSON backup, phrases |
| `lib/state` | `AppController`, the in-memory copy of the database the UI renders |
| `lib/platform` | Channel to the Android code |
| `lib/ui`, `lib/theme`, `lib/l10n` | Screens, visual identity, translatable strings |
| `android/app/src/main/kotlin` | Notifications, alarms, home-screen widget, file pickers |

## One source of truth

The app, the notifications and the widget share one SQLite file. The Kotlin
code reads and writes it directly, so completing a task from the widget does
not have to start the Flutter engine. The primary key of `completions`
(`task_id`, `day`) makes a second completion on the same day impossible.

The recurrence rule therefore exists in Dart and in Kotlin. Both test suites
run the cases in `test/fixtures/recurrence_cases.json` to keep them in step.

## Changing the database

1. Add a step to `AppDatabase.migrations` and raise `schemaVersion`.
2. Raise `AmdaitStore.SCHEMA_VERSION` and adapt its queries.
3. Extend `BackupService` so that older backups can still be restored.

## Commands

```
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

The Kotlin unit tests run with `gradlew :app:testDebugUnitTest` in `android/`.

## Release signing

Run this once. It asks for a password, creates the key outside the repository
and writes `android/key.properties`, which Git ignores:

```
powershell -ExecutionPolicy Bypass -File tool/create_signing_key.ps1
```

Back up both the key file and the password: installed copies only accept
updates signed with the same key. Release builds fail while the key is missing.
