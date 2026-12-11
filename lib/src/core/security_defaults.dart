abstract final class SecurityDefaults {
  static const autoLockDelay = Duration(minutes: 1);
  static const clipboardClearDelay = Duration(seconds: 30);
  static const passwordLength = 20;

  static const allowedAutoLockDelays = <Duration>[
    Duration.zero,
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 5),
  ];

  static const allowedClipboardClearDelays = <Duration>[
    Duration(seconds: 30),
    Duration(seconds: 60),
    Duration(seconds: 120),
  ];
}
