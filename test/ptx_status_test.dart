import 'package:flutter_test/flutter_test.dart';
import 'package:ble_nfc_wlc_ios/ptx_status.dart';

void main() {
  test('Regression: protocol error is not ADC clipping', () {
    expect(ptxStatusName(0x0100), 'NSC protocol error');
    expect(ptxStatusName(0x0018),
        'ADC clipping (lower the amplitude / check the antenna)');
    expect(formatPtxStatus(0x0100), '0x0100 — NSC protocol error');
  });

  test('Representative status from every group', () {
    const expected = {
      0x0000: 'Success',
      0x001D: 'SEN pin error',
      0x010E: 'NSC internal error',
      0x0205: 'Timer stop failed',
      0x0308: 'HIP RX frame: command mismatch',
      0x0405: 'TFCI LOG mismatch',
      0x0503: 'NCI parameter corrupted',
      0x0602: 'SWP deactivation error',
      0x0701: 'HCI RF parameters not written',
      0x080B: 'NDEF tag NACK',
      0x0903: 'MFCC insufficient resources',
      0x0A01: 'FeliCa permission denied',
      0x0B00: 'PSL enable signal missing',
      0xC009: 'LLCP remote RW full',
      0xD009: 'SNEP operation failed',
      0xE00C: 'WLC WPT stopped: timeout',
    };
    expected.forEach((code, name) => expect(ptxStatusName(code), name));
  });

  test('Unknown statuses retain full raw code', () {
    expect(formatPtxStatus(0xFFFF), '0xFFFF — Unknown PTX status');
    expect(formatPtxStatus(0x00010100), '0x10100 — Unknown PTX status');
  });
}
