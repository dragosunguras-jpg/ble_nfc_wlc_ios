import 'package:flutter_test/flutter_test.dart';
import 'package:ble_nfc_wlc_ios/main.dart';
import 'package:ble_nfc_wlc_ios/ptx_status.dart';

void main() {
  test('Default PSL Start payload is unchanged', () {
    final p = QParams();
    expect(p.valid, isTrue);
    expect(p.encodeStart(), [0x01, 0x40, 0x06, 0x05, 0x03, 0x01, 0x64]);
    expect(p.points, 320);
    expect(QParams(continuous: false).encodeStart()[5], 0);
    expect(QParams(avgIndex: 6).valid, isFalse);
  });

  test('PSL status preserves opaque little-endian error', () {
    final s = PslStatus.parse([0, 1, 0, 0, 0, 0, 1, 0, 0])!;
    expect(s.state, 0);
    expect(s.continuous, isTrue);
    expect(s.error, 0x0100);
    expect(ptxStatusHex(s.error), '0x0100');
    expect(PslStatus.parse([0, 1, 0, 0, 0, 0, 1, 0]), isNull);
  });

  const idle = PslStatus(0, true, 0, 0);
  test('Idle with an error exits pending Start with the correct description', () {
    const failed = PslStatus(0, true, 0, 0x0100);
    final message = qActionOutcome(QAction.start, failed, idle, false)!;
    expect(message, contains('0x0100'));
    expect(message, contains('NSC protocol error'));
    expect(message, contains('Start not confirmed'));
    expect(message, isNot(contains('ADC clipping')));
  });

  test('Idle without progress cannot confirm Start', () {
    expect(qActionOutcome(QAction.start, idle, idle, false), isNull);
  });

  test('Measuring state and a completed single sweep confirm Start', () {
    const active = PslStatus(1, true, 0, 0);
    const complete = PslStatus(0, false, 1, 0);
    expect(qActionOutcome(QAction.start, active, idle, false), 'Measurement started.');
    expect(qActionOutcome(QAction.start, complete, idle, false), contains('completed'));
    expect(qActionOutcome(QAction.start, idle, idle, true), contains('completed'));
  });

  test('Stop waits for idle and preserves firmware errors', () {
    const restarting = PslStatus(2, true, 0, 0);
    const failed = PslStatus(0, true, 0, 0x0100);
    expect(qActionOutcome(QAction.stop, restarting, null, false), isNull);
    expect(qActionOutcome(QAction.stop, idle, null, false), 'Reader running again.');
    expect(qActionOutcome(QAction.stop, failed, null, false), contains('0x0100'));
  });
}

