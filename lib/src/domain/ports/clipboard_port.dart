abstract interface class ClipboardPort {
  Future<void> writeText(String text);

  Future<String?> readText();

  Future<void> clear();
}
