import 'package:flutter/widgets.dart';

import '../protection/screen_protection.dart';

/// Enables screen protection while [child] is mounted.
///
/// Use this for page-specific protection. Protection goes off only when no
/// other scope is mounted and `enableScreenProtection()` is not active.
class ScreenProtectionScope extends StatefulWidget {
  final Widget child;

  /// If false, protection stays on for the whole app after dispose, until
  /// `disableScreenProtection()`.
  final bool disableOnDispose;

  const ScreenProtectionScope({
    super.key,
    required this.child,
    this.disableOnDispose = true,
  });

  @override
  State<ScreenProtectionScope> createState() => _ScreenProtectionScopeState();
}

class _ScreenProtectionScopeState extends State<ScreenProtectionScope> {
  @override
  void initState() {
    super.initState();
    ScreenProtection.addPage();
  }

  @override
  void dispose() {
    ScreenProtection.removePage(keepProtection: !widget.disableOnDispose);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
