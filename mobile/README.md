# Arrivo – Flutter app

Mobile app for Arrivo, built on the same architecture as the website: it talks to the
FastAPI backend in `../backend` (the same `/api` endpoints the React site uses).

- **Staff:** Admin, Reception, Security and Host dashboards, each picked by the signed-in role.
- **Visitors:** "I'm a visitor – open my invitation" on the login screen → register → QR pass.

## 1. Install Flutter (once)

Install Flutter **3.50 or newer**: https://docs.flutter.dev/get-started/install
Check it with `flutter doctor`. Since 3.50 the Material widgets come from the `material_ui`
package, which is already listed in `pubspec.yaml`.

## 2. Create the platform folders (once)

This folder has the app code (`lib/`, `test/`, `pubspec.yaml`) but not the Android/iOS/web
project files. Flutter creates them without touching the existing code:

```bash
cd mobile
flutter create . --project-name arrivo --org com.arrivo --platforms android,ios,web
flutter pub get
```

## 3. Platform settings (once)

The demo backend uses plain `http://`, and the scanner needs the camera.

**Android** – in `android/app/src/main/AndroidManifest.xml`:

```xml
<manifest ...>
    <uses-permission android:name="android.permission.INTERNET" />
    <application
        android:usesCleartextTraffic="true"
        ...>
```

**iOS** – in `ios/Runner/Info.plist`, inside `<dict>`:

```xml
<key>NSCameraUsageDescription</key>
<string>Used to scan visitor QR passes.</string>
<key>NSAppTransportSecurity</key>
<dict>
    <key>NSAllowsArbitraryLoads</key>
    <true/>
</dict>
```

Remove the cleartext / arbitrary-loads settings once the backend uses HTTPS.

## 4. Run

Start the backend first (see the main README), then:

| Where the app runs | Command |
|---|---|
| Android emulator | `flutter run` (uses `http://10.0.2.2:8000` automatically) |
| Real phone on the same Wi-Fi | `flutter run --dart-define=API_URL=http://<your-PC-IP>:8000` |
| Chrome | `flutter run -d chrome` (uses `http://localhost:8000`) |
| Any browser | `flutter run -d web-server --web-port 8081`, then open http://localhost:8081 |

For a real phone, start the backend so other devices can reach it:

```bash
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Optional: `--dart-define=WEB_URL=http://<your-PC-IP>:5173` sets the website address used in
the invitation links a host copies.

## 5. Check

```bash
flutter analyze
flutter test
```

## Demo accounts (password: `DEMO_PASSWORD` in backend/.env)

| Email | Role |
|---|---|
| admin@arrivo.test | Administrator |
| reception@arrivo.test | Receptionist |
| security@arrivo.test | Security guard |
| priya@arrivo.test | Employee (host) |
| ravi@arrivo.test | Employee (Priya's backup) |

Tap a demo account chip on the login screen to fill in the email.

## Code layout

```
lib/
  main.dart                 app start: restores the saved sign-in, opens the right home screen
  routes.dart               home screen per role, sign out
  config.dart               API_URL / WEB_URL
  theme.dart                colours, status colours, button styles, Material 3 theme
  models.dart               User, Visit, Escalation, AppNotification
  services/api.dart         http calls with the Bearer token; ApiException with the server's message
  services/auth.dart        login, logout, restore (token kept with shared_preferences)
  utils/format.dart         time, date, countdown and text helpers
  utils/feedback.dart       snackbar messages; runAction() for one-tap API actions
  widgets/
    dashboard_page.dart     gradient header with user, bell, sign out and stat tiles
    section.dart            white card sections, empty state, error box, detail rows
    visit_card.dart         waiting-board card (countdown, orange when escalated) and VisitRow
    countdown.dart          1-second ticker for the 5-minute host reply timer
    auto_refresh.dart       reloads a screen every 10 seconds
    notification_bell.dart  unread badge and notification list
    form_sheet.dart         bottom-sheet forms and their fields
    check_in_sheet.dart     scan or type a QR code to check a visitor in
    avatar.dart, status_badge.dart
  screens/
    login_screen.dart       sign in, demo accounts, visitor invitation
    host_screen.dart        arrival alerts and replies, walk-in approvals, invites, my visits
    reception_screen.dart   waiting board, walk-ins, expected today, check in
    security_screen.dart    scan at the gate, visitors on site, expected today
    admin_screen.dart       Staff, Reports and Settings tabs
    scanner_screen.dart     camera QR scanner (mobile_scanner)
    portal/register_screen.dart, portal/pass_screen.dart
```

## Notes

- Data is stored in MySQL by the backend (see the main README to set it up).
- The demo sign-in token is the user id. Replace it with a signed JWT (as in the design PDF) before real use.
- The camera scanner works on Android, iOS and web. Typing the code always works.
