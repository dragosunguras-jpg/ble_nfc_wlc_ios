# BLE NFC WLC iOS — 0.1.0, build 14

Build 14 includes build 13 PSL state fixes and diagnostics, plus the complete 124-entry PTX status table supplied from the Android companion app.

- `0x0100` = NSC protocol error; `0x0018` = ADC clipping.
- PTX205R PSL/Polling display and logs now include the hexadecimal code and its name. Unknown values retain the entire raw code; there is no truncation.
- Copy diagnostics keeps raw BLE TX/RX as well as decoded status.
- No changes to the firmware, BLE wire format, control commands or measurement settings.
- The PTX30W WLC System Status and OEM error fields retain their existing handling; their status encoding has not been verified to be the same PTX SDK enum.
- The mapping identifies an error, not the underlying cause. The origin of the NSC protocol error still needs investigation in the Zephyr firmware.

## Install into existing Git checkout
Copy the following files from this archive (includes all build 13 changes):
- lib/main.dart
- lib/ptx_status.dart
- pubspec.yaml
- test/widget_test.dart
- test/ptx_status_test.dart
- UPDATE_BUILD_13.md
- UPDATE_BUILD_14.md

Keep existing .git and iOS signing configuration. Use build 14 or the next unused build number in App Store Connect.

```powershell
flutter pub get
flutter analyze
flutter test
git add .
git commit -m "Decode PTX SDK status codes and improve PSL diagnostics"
git push
```

Test through the same Codemagic/TestFlight workflow. In PSL, reproduce the error and use Copy diagnostics to capture raw BLE values and the actual decoded error.

Static validation and ZIP integrity checks were performed. Flutter/Dart, iOS build tools and the real BLE board are unavailable in the editing environment, so compilation and hardware validation remain outstanding.
