# Group Task Manager

An offline Flutter app for organizing group members and tracking tasks. Accounts,
group members, and tasks are stored locally in SQLite. On Android, SQLite uses
the native database; in browsers, SQLite runs locally through WebAssembly and is
persisted by the browser. Passwords are stored as salted PBKDF2-SHA256 hashes.

## Run

```sh
flutter pub get
flutter run
```

On a new device, set up the single Leader account from the login screen. The
Leader creates Member accounts from Group Members; each member signs in with
their own username and password. Everyone uses the same local SQLite group:
members see and update only their assigned tasks, while the Leader manages
members and tasks. Use Settings to log out and switch accounts. Logging out
does not delete data saved on the device.
