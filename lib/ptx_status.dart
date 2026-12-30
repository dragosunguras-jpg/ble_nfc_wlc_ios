/// PTX SDK status values supplied from the Android companion app.
/// Keep the entire received code; do not mask off higher bytes or bits.
const Map<int, String> ptxStatusNames = {
  0x0000: 'Success',

  // Generic
  0x0001: 'Invalid parameter',
  0x0002: 'Internal error',
  0x0003: 'Timeout',
  0x0004: 'Invalid state',
  0x0005: 'Invalid bitrate',
  0x0006: 'Interface open failed',
  0x0007: 'Interface close failed',
  0x0008: 'Interface TX failed',
  0x0009: 'Interface RX failed',
  0x000A: 'Interface NSS error',
  0x000B: 'Interface RX IRQ error',
  0x000C: 'Interface IRQ read error',
  0x000D: 'Interface timeout',
  0x000E: 'Transfer aborted',
  0x000F: 'Insufficient resources',
  0x0010: 'Not found',
  0x0011: 'IRQ pin direction error',
  0x0012: 'IRQ pin edge error',
  0x0013: 'IRQ pin value error',
  0x0014: 'Not implemented',
  0x0015: 'Feature disabled',
  0x0016: 'Access denied',
  0x0017: 'Not permitted',
  0x0018: 'ADC clipping (lower the amplitude / check the antenna)',
  0x0019: 'Not available',
  0x001A: 'Wrong hardware (silicon incompatible with SDK)',
  0x001B: 'Invalid firmware',
  0x001C: 'Value out of range',
  0x001D: 'SEN pin error',

  // NSC
  0x0100: 'NSC protocol error',
  0x0101: 'NSC RF error',
  0x0102: 'No RF config tag available',
  0x0103: 'Tag does not fit into the buffer',
  0x0104: 'Tag never fits into the transfer buffer',
  0x0105: 'RX message too long',
  0x0106: 'RF configuration not supported',
  0x0107: 'Firmware download denied',
  0x0108: 'Exited standby in discovery state',
  0x0109: 'Collision during data exchange',
  0x010A: 'Critical system error',
  0x010B: 'Invalid data length',
  0x010C: 'Residual bits detected',
  0x010D: 'NSC insufficient resources',
  0x010E: 'NSC internal error',

  // HAL
  0x0200: 'HAL operation cancelled',
  0x0201: 'Timer function not set',
  0x0202: 'Timer open failed',
  0x0203: 'Timer close failed',
  0x0204: 'Timer start failed',
  0x0205: 'Timer stop failed',

  // HIP
  0x0300: 'HIP NACK: invalid command',
  0x0301: 'HIP NACK: invalid length',
  0x0302: 'HIP NACK: CRC error',
  0x0303: 'HIP NACK: invalid parameter',
  0x0304: 'HIP NACK: write buffer full',
  0x0305: 'HIP RX frame: invalid length',
  0x0306: 'HIP RX frame: CRC error',
  0x0307: 'HIP RX buffer too small',
  0x0308: 'HIP RX frame: command mismatch',

  // TFCI
  0x0400: 'TFCI HAL mismatch',
  0x0401: 'TFCI HIP mismatch',
  0x0402: 'TFCI wrapper not included in build',
  0x0403: 'TFCI logger comm not available',
  0x0404: 'TFCI NDEF invalid size',
  0x0405: 'TFCI LOG mismatch',

  // NCI
  0x0500: 'NCI ignore message',
  0x0501: 'NCI interface mapping error',
  0x0502: 'NCI interface extension mapping error',
  0x0503: 'NCI parameter corrupted',

  // SWP
  0x0600: 'SWP activation failed',
  0x0601: 'SWP identity error',
  0x0602: 'SWP deactivation error',

  // HCI
  0x0700: 'HCI pipe not opened',
  0x0701: 'HCI RF parameters not written',

  // NDEF
  0x0800: 'NDEF unsupported',
  0x0801: 'NDEF no messages',
  0x0802: 'NDEF invalid tag type',
  0x0803: 'NDEF tag access denied',
  0x0804: 'NDEF invalid tag state',
  0x0805: 'NDEF TLV overwrite error',
  0x0806: 'NDEF protocol error',
  0x0807: 'NDEF insufficient resources',
  0x0808: 'NDEF assertion error',
  0x0809: 'NDEF not found',
  0x080A: 'NDEF T3T write in progress',
  0x080B: 'NDEF tag NACK',

  // MFCC
  0x0900: 'MFCC authentication failed',
  0x0901: 'MFCC NACK',
  0x0902: 'MFCC protocol error',
  0x0903: 'MFCC insufficient resources',

  // FeliCa
  0x0A00: 'FeliCa protocol error',
  0x0A01: 'FeliCa permission denied',

  // PSL
  0x0B00: 'PSL enable signal missing',

  // LLCP
  0xC001: 'LLCP invalid parameter',
  0xC002: 'LLCP version agreement failure',
  0xC003: 'LLCP MAC deactivated by remote',
  0xC004: 'LLCP timeout',
  0xC005: 'LLCP disconnected by remote',
  0xC006: 'LLCP connection disconnected by remote',
  0xC007: 'LLCP remote peer busy',
  0xC008: 'LLCP frame rejected (FRMR)',
  0xC009: 'LLCP remote RW full',

  // SNEP
  0xD001: 'SNEP invalid parameter',
  0xD002: 'SNEP invalid state',
  0xD003: 'SNEP LLCP not supported',
  0xD004: 'SNEP LLCP protocol error',
  0xD005: 'SNEP LLCP unknown error',
  0xD006: 'SNEP timeout',
  0xD007: 'SNEP connection loss',
  0xD008: 'SNEP link loss',
  0xD009: 'SNEP operation failed',

  // WLC
  0xE001: 'WLC invalid state',
  0xE002: 'WLC incompatible tag protocol',
  0xE003: 'WLC invalid protocol version',
  0xE004: 'WLC capability record missing',
  0xE005: 'WLC negotiation: max retries',
  0xE006: 'WLC control record missing',
  0xE007: 'WLC control: max retries',
  0xE008: 'WLC invalid mode',
  0xE009: 'WLC protocol error',
  0xE00A: 'WLC invalid hold-off duration',
  0xE00B: 'WLC WPT stopped: impedance change (ICD)',
  0xE00C: 'WLC WPT stopped: timeout',
};

String ptxStatusName(int code) => ptxStatusNames[code] ?? 'Unknown PTX status';

String ptxStatusHex(int code) => '0x${code.toRadixString(16).toUpperCase().padLeft(4, '0')}';

String formatPtxStatus(int code) => '${ptxStatusHex(code)} — ${ptxStatusName(code)}';
