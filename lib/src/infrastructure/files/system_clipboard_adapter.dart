import 'package:flutter/services.dart';
import 'package:my_key_pocket/src/domain/ports/clipboard_port.dart';

final class SystemClipboardAdapter implements ClipboardPort {
  const SystemClipboardAdapter();

  @override
  Future<void> clear() {
    return Clipboard.setData(const ClipboardData(text: ''));
  }

  @override
  Future<String?> readText() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    return data?.text;
  }

  @override
  Future<void> writeText(String text) {
    return Clipboard.setData(ClipboardData(text: text));
  }
}
