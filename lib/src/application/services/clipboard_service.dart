import 'package:my_key_pocket/src/domain/ports/clipboard_port.dart';

class ClipboardService {
  const ClipboardService({required ClipboardPort clipboard})
      : _clipboard = clipboard;

  final ClipboardPort _clipboard;

  Future<void> copySecret({
    required String value,
    required Duration clearAfter,
  }) =>
      _clipboard.writeSensitiveText(value, clearAfter: clearAfter);
}
