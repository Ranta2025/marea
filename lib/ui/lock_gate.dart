import 'package:material_ui/material_ui.dart';

import '../state/app_model.dart';
import 'palette.dart';

/// Covers the whole app until she unlocks it, when the lock is on.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.child});

  final Widget child;

  /// Leaving for less than this does not lock again.
  static const grace = Duration(seconds: 30);

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  AppModel? _model;
  bool _locked = false;
  bool _asking = false;
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final first = _model == null;
    _model = AppScope.of(context);
    if (first && _model!.settings.lock) {
      _locked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final model = _model;
    if (model == null) return;
    if (state == AppLifecycleState.paused) _leftAt ??= DateTime.now();
    if (state != AppLifecycleState.resumed) return;
    final left = _leftAt;
    _leftAt = null;
    model.refresh();
    // The unlock screen itself also leaves the app for a moment.
    if (_asking || !model.settings.lock) return;
    if (left != null && DateTime.now().difference(left) >= LockGate.grace) {
      setState(() => _locked = true);
      _ask();
    }
  }

  Future<void> _ask() async {
    if (_asking) return;
    _asking = true;
    try {
      final privacy = _model!.privacy;
      // Without any lock on the phone there is nothing to ask for.
      final open = !await privacy.canLock() || await privacy.unlock();
      if (open && mounted) setState(() => _locked = false);
    } catch (error) {
      debugPrint('Unlock failed: $error'); // Stays locked; she can retry.
    } finally {
      _asking = false;
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      ExcludeFocus(
        excluding: _locked,
        child: ExcludeSemantics(excluding: _locked, child: widget.child),
      ),
      if (_locked)
        Positioned.fill(
          child: Material(
            color: context.colors.background,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 48,
                      color: context.colors.deep,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Marea está bloqueada',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 32),
                    FilledButton(
                      onPressed: _ask,
                      child: const Text('Desbloquear'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
