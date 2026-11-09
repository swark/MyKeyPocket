import 'package:my_key_pocket/src/domain/ports/clipboard_port.dart';

class ClipboardService {
  const ClipboardService({required ClipboardPort clipboard})
      : _clipboard = clipboard;

  final ClipboardPort _clipboard;

  Future<void> copySecret({
    required String value,
    required Duration clearAfter,
  }) async {
    await _clipboard.writeText(value);
    await Future<void>.delayed(clearAfter);

    // Never erase content the user copied after MyKeyPocket wrote the secret.
    if (await _clipboard.readText() == value) {
      await _clipboard.clear();
    }
  }
}
