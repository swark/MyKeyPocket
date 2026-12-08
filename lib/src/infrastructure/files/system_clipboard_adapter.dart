import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:my_key_pocket/src/domain/ports/clipboard_port.dart';

final class SystemClipboardAdapter implements ClipboardPort {
  const SystemClipboardAdapter();

  static const _channel = MethodChannel('dev.mykeypocket/sensitive_clipboard');

  @override
  Future<void> writeSensitiveText(String text,
      {required Duration clearAfter}) async {
    await _channel.invokeMethod<void>('copy', {
      'text': text,
      'expiryMilliseconds': clearAfter.inMilliseconds,
    });
    // iOS expires its own pasteboard item, including while the app is paused.
    if (defaultTargetPlatform != TargetPlatform.android) return;
    await Future<void>.delayed(clearAfter);
    final current = await Clipboard.getData(Clipboard.kTextPlain);
    if (current?.text == text) {
      await Clipboard.setData(const ClipboardData(text: ''));
    }
  }
}
