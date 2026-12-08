# VVU Campus Safety

Smart Campus Emergency and Safety Mobile Application for Valley View University, Oyibi
(BSc Information Technology final-year project).

One Flutter code base:

- **Android / iOS app** for students, staff, visitors and security officers: one-touch SOS with
  live GPS tracking, incident reporting with photo/video evidence, emergency contacts, alerts.
- **Web admin dashboard** (Flutter Web): live SOS alerts, incident management with response teams,
  reports and charts, heatmap of high-risk areas, PDF export, user management, ID registry,
  announcements, audit logs and settings.

Backend: Firebase (Authentication, Cloud Firestore, Cloud Storage, Cloud Messaging).

## Quick start

```bash
flutter pub get
flutter run            # phone / emulator
flutter run -d chrome  # admin dashboard
```

Until Firebase is connected the app runs in **demo mode** with sample data
(`admin@vvu.demo`, `officer@vvu.demo`, `student@vvu.demo`, password `demo1234`).

See **[SETUP.md](SETUP.md)** for Android Studio setup, connecting Firebase, deployment,
and a table mapping every requirement to the code.

## Tests

```bash
flutter test
```
