abstract interface class ClipboardPort {
  Future<void> writeSensitiveText(String text, {required Duration clearAfter});
}
