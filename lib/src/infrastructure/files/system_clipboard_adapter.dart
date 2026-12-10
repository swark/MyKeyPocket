import 'package:flutter/services.dart';
import 'package:my_key_pocket/src/domain/ports/clipboard_port.dart';

final class SystemClipboardAdapter implements ClipboardPort {
  const SystemClipboardAdapter();

  static const _channel = MethodChannel('dev.mykeypocket/sensitive_clipboard');

  @override
  Future<void> writeSensitiveText(String text,
          {required Duration clearAfter}) =>
      _channel.invokeMethod<void>('copy', {
        'text': text,
        'expiryMilliseconds': clearAfter.inMilliseconds,
      });
}
