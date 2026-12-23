import 'package:flutter/material.dart';
import 'package:nebula/screens/lock_screen.dart';
import 'package:nebula/services/settings_service.dart';

/// Affiche l'écran de code par-dessus l'appli quand le verrouillage est activé :
/// au démarrage, et après 1 minute passée en arrière-plan.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.child});

  final Widget child;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  bool _checked = false;
  bool _locked = false;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _check() async {
    final pin = await SettingsService.getPinHash();
    if (!mounted) return;
    setState(() {
      _locked = pin != null;
      _checked = true;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final t = _pausedAt;
      _pausedAt = null;
      if (t != null && DateTime.now().difference(t) > const Duration(minutes: 1)) {
        _relock();
      }
    }
  }

  Future<void> _relock() async {
    final pin = await SettingsService.getPinHash();
    if (pin != null && mounted) setState(() => _locked = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_checked) return const Scaffold(body: SizedBox.expand());
    return Stack(
      children: [
        widget.child,
        if (_locked)
          Positioned.fill(
            child: LockScreen(onUnlocked: () => setState(() => _locked = false)),
          ),
      ],
    );
  }
}
