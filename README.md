# CleanVisor (Flutter)

Cross-platform mobile app prototype for cleanliness tracking using QR codes.

## Prerequisites (Windows)

1. Install Flutter SDK (stable) and add `flutter/bin` to PATH:
   - Docs: https://docs.flutter.dev/get-started/install/windows
2. Install Android Studio and SDK; create an Android emulator (or use a device).
3. New terminal → verify:

```
flutter doctor
```

If prompted, accept Android licenses:

```
flutter doctor --android-licenses
```

## Setup

From the project root (`C:\\Users\\Pranali\\cleanvisor`):

```
flutter create .
flutter pub get
```

## Run

Start an emulator or connect a device, then:

```
flutter run
```

## Shared Secret

The QR signing secret must match between generator and scanner.
- Default used in code: `ORG_SECRET_123`
- You can change it at:
  - `lib/screens/generate_qr_screen.dart` (default in the input field)
  - `lib/screens/supervisor_scan_screen.dart` (`_secret` constant)

## Flows

- Generate QR: Home → "Generate QR (Admin Tool)" → fill IDs → set secret → Generate.
- Supervisor: Login as Supervisor → Scan QR → mark Clean/Issue → Submit.
- Admin: Login as Admin → view KPIs + list → export CSV via top-right icon.

## Notes

- iOS build requires macOS + Xcode.
- If builds get stuck after dependency changes:

```
flutter clean
flutter pub get
flutter run
```




