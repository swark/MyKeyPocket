class PasswordGenerationOptions {
  const PasswordGenerationOptions({
    this.length = 20,
    this.includeUppercase = true,
    this.includeLowercase = true,
    this.includeNumbers = true,
    this.includeSymbols = true,
  });

  final int length;
  final bool includeUppercase;
  final bool includeLowercase;
  final bool includeNumbers;
  final bool includeSymbols;

  bool get hasCharacterSet =>
      includeUppercase || includeLowercase || includeNumbers || includeSymbols;

  void validate() {
    if (length < 8 || length > 256) {
      throw const FormatException('Password length must be between 8 and 256.');
    }
    if (!hasCharacterSet) {
      throw const FormatException('At least one character set is required.');
    }
  }
}
