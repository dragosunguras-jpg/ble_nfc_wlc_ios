# BLE NFC WLC iOS — 0.1.0, build 13

Based on the supplied build 12 archive. No firmware, UUID, PSL wire format, NFC, WLC, OEM or polling configuration changes.

## PSL changes
- Display firmware error code without assuming the code means ADC clipping.
- Wait for actual status instead of claiming the reader is already stopped.
- Guard repeated Start/Stop during an outstanding request. No automatic retries of these two BLE writes (a missing response does not prove a command was not delivered).
- After 10 seconds without a confirming status, read PSL status once. A missing/malformed read leaves the status unconfirmed; manually refresh before starting again.
- Show raw PSL status and provide Refresh status and Copy diagnostics. Overview events record PSL TX and significant status RX.
- Replace the obsolete Flutter counter test (referenced an absent MyApp) with targeted protocol and action-outcome tests.

The firmware status field layout and error meanings are not verified against the Zephyr implementation. A status containing a non-zero historical error is reported as such, not assigned a physical diagnosis.

## Install into existing Git checkout
Copy only lib/main.dart, pubspec.yaml, test/widget_test.dart and this update note into the existing project. Keep the existing .git and iOS signing configuration. Build number is 13; if it is already used in App Store Connect use the next unused build number.

```powershell
flutter pub get
flutter analyze
flutter test
git add lib/main.dart pubspec.yaml test/widget_test.dart UPDATE_BUILD_13.md
git commit -m "Fix PSL state handling and add BLE diagnostics"
git push
```

Build with the existing Codemagic iOS workflow and test via TestFlight.

## Hardware acceptance tests
1. Connect; PSL status is read. Start only becomes available when the reported state is idle.
2. With 1600 kHz / 5 kHz / 8 samples / Continuous enabled, TX is 01 40 06 05 03 01.
3. On 0x0100 with an idle state, no perpetual Starting message or unverified ADC explanation is shown. Copy diagnostics and compare byte layout with the firmware.
4. Verify success, continuous Stop, single sweep, duplicate taps, lost notification, refresh and reconnect.
5. Confirm that card reader, polling, WLC and OEM behave as before.

Flutter/Dart and real BLE/iOS hardware are unavailable in the editing environment; tests are supplied but not executed here. The archive is source code, not a signed build.
