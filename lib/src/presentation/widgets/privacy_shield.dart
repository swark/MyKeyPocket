import 'package:flutter/material.dart';

/// Covers sensitive content as soon as the Flutter lifecycle leaves resumed.
///
/// Complements Android's secure window and iOS's native scene privacy cover.
class PrivacyShield extends StatefulWidget {
  const PrivacyShield({required this.child, super.key});

  final Widget child;

  @override
  State<PrivacyShield> createState() => _PrivacyShieldState();
}

class _PrivacyShieldState extends State<PrivacyShield>
    with WidgetsBindingObserver {
  bool _isCovered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final shouldCover = state != AppLifecycleState.resumed;
    if (_isCovered != shouldCover && mounted) {
      setState(() => _isCovered = shouldCover);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_isCovered)
          const ColoredBox(
            key: ValueKey('privacy-shield'),
            color: Color(0xFF10251E),
            child: Center(
              child: Icon(Icons.lock, color: Colors.white, size: 48),
            ),
          ),
      ],
    );
  }
}
