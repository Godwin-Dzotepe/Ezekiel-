# VVU Campus Safety – Setup Guide

Smart Campus Emergency and Safety Mobile Application for Valley View University, Oyibi.

One Flutter code base produces two applications:

| Platform | Who uses it | What it is |
|---|---|---|
| Android / iOS | Students, staff, visitors, security officers | Mobile app (SOS, reporting, live location, alerts) |
| Web | Administrators, security supervisors | Admin dashboard (incidents, users, analytics, heatmap) |

Backend: Firebase (Authentication, Cloud Firestore, Cloud Storage, Cloud Messaging).

---

## 0. Quick start – DEMO MODE (no Firebase needed)

Until Firebase is connected, the app runs in **demo mode**: an in-memory database
with sample users, incidents, teams and announcements. Everything works, but data
resets when the app restarts. Demo mode works in **debug** builds (normal "Run" in
Android Studio, `flutter run`, `flutter build web --debug`).

| Demo login | Password | Opens |
|---|---|---|
| admin@vvu.demo | demo1234 | Admin dashboard |
| officer@vvu.demo | demo1234 | Security officer app |
| student@vvu.demo | demo1234 | Student app |

The login screen has one-click buttons for each. In a web browser, the officer and
student apps are shown inside a phone frame.

### Run on an Android phone with Android Studio (e.g. on another laptop)

1. Install **Android Studio**: https://developer.android.com/studio
2. Install the **Flutter SDK**: https://docs.flutter.dev/get-started/install/windows/mobile
   (unzip to e.g. `C:\flutter` and add `C:\flutter\bin` to PATH).
3. In Android Studio: *Settings → Plugins* → install **Flutter** (Dart comes with it) → restart.
4. In a terminal run `flutter doctor --android-licenses` (accept all), then `flutter doctor`.
5. *File → Open* → choose the `vvu_campus_safety` folder. Click **Pub get** when asked
   (or run `flutter pub get`).
6. Start an emulator (*Device Manager → Create device*) or plug in an Android phone with
   USB debugging on, choose it in the device list, and press **Run ▶**.

### Run the web version locally (XAMPP)

```bash
flutter build web --debug --base-href /Ezekeil/admin/
```
Copy the contents of `build/web` into `C:\xampp\htdocs\Ezekeil\admin\`, start Apache,
and open http://localhost/Ezekeil/admin/ (or simply `flutter run -d chrome`).

### Automated tests

`flutter test` runs 14 tests covering login, ID registration, SOS, live location,
reporting, incident workflow, contacts, announcements, registry import, settings and
every screen.

---

## 1. Create the Firebase project

1. Go to https://console.firebase.google.com and create a project (e.g. `vvu-campus-safety`).
2. **Authentication** → Get started → enable **Email/Password**.
3. **Firestore Database** → Create database → production mode → choose a region (e.g. `europe-west1`).
4. **Storage** → Get started (production mode).

## 2. Connect the app to Firebase

Run these in a terminal inside the `vvu_campus_safety` folder:

```bash
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli
flutterfire configure        # choose your project; tick android, ios, web
```

`flutterfire configure` replaces `lib/firebase_options.dart` with your real keys.

## 3. Deploy the security rules

```bash
firebase use --add           # choose your project
firebase deploy --only firestore,storage
```

## 4. Create the first administrator

1. Firebase console → **Authentication** → Add user → enter your email and a password.
2. Copy the new user's **User UID**.
3. **Firestore** → Start collection `users` → Document ID = that UID → fields:

| Field | Type | Value |
|---|---|---|
| name | string | Your name |
| email | string | your email |
| phone | string | your phone |
| idNumber | string | (blank) |
| role | string | `admin` |
| active | boolean | `true` |

You can now log in to the web dashboard as admin.

## 5. Run the admin dashboard (web)

```bash
flutter run -d chrome
```

Then, in the dashboard:
1. **ID Registry** → *Add / import IDs*: paste the student and staff list (`ID, Name, student|staff`), one per line. Only these IDs can register in the app.
2. **Response Teams** → create teams (e.g. *Main Gate*, *Hostels Patrol*).
3. **Users** → *Create account* for each security officer (role *Security Officer*) and assign a team.
4. **Settings** → set the real campus security phone number.

### Hosting the dashboard
* **Firebase Hosting:** `flutter build web` then `firebase deploy --only hosting`.
* **XAMPP (local):** `flutter build web --base-href /Ezekeil/admin/` (after Firebase is connected; use `--debug` while in demo mode), then copy the contents of `build/web` into `C:\xampp\htdocs\Ezekeil\admin\` and open http://localhost/Ezekeil/admin/

## 6. Run the mobile app (Android)

1. Install **Android Studio** (includes the Android SDK), open it once to finish setup, then run `flutter doctor`.
2. Connect an Android phone with USB debugging on (or start an emulator).
3. `flutter run`
4. To produce an installable file: `flutter build apk --release` → `build/app/outputs/flutter-apk/app-release.apk`.

## 7. (Optional) Push notifications when the app is closed

The app already shows alerts while it is open. To also receive them when it is closed,
upgrade the Firebase project to the **Blaze** plan and deploy the Cloud Function:

```bash
cd functions && npm install && cd ..
firebase deploy --only functions
```

## 8. Backups

Firebase console → Firestore → **Disaster recovery** → enable **scheduled daily backups**
(or point-in-time recovery). Reports can also be exported as PDF from *Reports & Analytics*.

---

## How the requirements (Chapter 4) are implemented

| Requirement | Where |
|---|---|
| 4.2.1 User authentication (ID verification, roles, password reset/change) | `lib/auth/`, `lib/services/auth_service.dart`, ID Registry page |
| 4.2.2 Emergency SOS (one-touch, alert security, live GPS) | `lib/mobile/home_sos_screen.dart` |
| 4.2.3 Incident reporting (description, photo/video, location, notify) | `lib/mobile/report_screen.dart` |
| 4.2.4 Live location tracking (continuous until resolved, navigation) | `lib/mobile/sos_active_screen.dart`, *Navigate* button |
| 4.2.5 Emergency contacts (add/edit/remove, SMS on SOS) | `lib/mobile/profile_screen.dart` |
| 4.2.6 Notifications & announcements | `lib/services/notification_service.dart`, `alert_service.dart`, Announcements page |
| 4.2.7 Incident management (assign team, progress, status) | `lib/widgets/incident_detail.dart` |
| 4.2.8 User management | `lib/admin/users_page.dart` |
| 4.2.9 Security dashboard | `lib/admin/dashboard_page.dart` |
| 4.2.10 Reports & analytics (charts, heatmap, PDF export) | `lib/admin/analytics_page.dart` |
| 4.2.11 Database management (secure storage, search, backup) | Firestore + `firestore.rules`, search on Incidents/Users pages |
| 4.2.12 System administration (settings, audit logs) | `lib/admin/settings_page.dart`, `audit_page.dart` |
| 4.3.1 Security (role-based access, hashed passwords) | `firestore.rules`, `storage.rules`; Firebase Auth stores passwords hashed (scrypt) |

## Firestore data structure

| Collection | Contents |
|---|---|
| `users/{uid}` | name, email, phone, idNumber, role, active, teamId, fcmToken |
| `users/{uid}/contacts` | emergency contacts |
| `id_registry/{ID}` | valid student/staff IDs, role, claimedBy |
| `incidents/{id}` | kind (sos/report), category, description, mediaUrls, location, reporter, status, team, liveTracking, timestamps |
| `incidents/{id}/updates` | status timeline |
| `notifications` | alerts (audience: user / security / all) and announcements |
| `teams` | response teams |
| `audit_logs` | who did what, when |
| `settings/app` | security phone, SOS message, location interval |

## Limitations to note in the report

* Live location is shared while the SOS screen is open (foreground tracking). Background tracking would need extra OS permissions.
* Text messages to emergency contacts open the phone's SMS app pre-filled; the user presses *Send*. Fully automatic SMS needs a paid SMS gateway.
* Map tiles come from OpenStreetMap (free, no API key).
