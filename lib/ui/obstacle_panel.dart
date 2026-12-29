import 'package:material_ui/material_ui.dart';

import '../services/notifications.dart';
import '../state/app_model.dart';
import 'common.dart';

/// What on her phone would delay or hide the reminders, and how to fix it.
class ObstaclePanel extends StatefulWidget {
  const ObstaclePanel({super.key, this.battery = true});

  /// Whether being on time matters here, and not only arriving.
  final bool battery;

  @override
  State<ObstaclePanel> createState() => _ObstaclePanelState();
}

class _ObstaclePanelState extends State<ObstaclePanel> {
  Set<Obstacle> _found = const {};
  late final _listener = AppLifecycleListener(onResume: _look);

  @override
  void initState() {
    super.initState();
    _listener;
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  Future<void> _look() async {
    if (!mounted) return;
    final scheduler = AppScope.of(context).scheduler;
    try {
      final found = await scheduler.obstacles();
      if (mounted) setState(() => _found = found);
    } catch (error) {
      debugPrint('The phone settings could not be read: $error');
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (_found.contains(Obstacle.notifications))
        _panel(
          'Los avisos están apagados',
          'Tu teléfono no deja que Marea te avise.',
          'Activar avisos',
          Obstacle.notifications,
        )
      else if (widget.battery && _found.contains(Obstacle.battery))
        _panel(
          'Para que lleguen a tiempo',
          'Tu teléfono puede dormir la app para ahorrar batería y atrasar los '
              'avisos. Permite que Marea funcione siempre.',
          'Permitir',
          Obstacle.battery,
        ),
    ],
  );

  Widget _panel(String title, String text, String button, Obstacle obstacle) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(title),
              const SizedBox(height: 4),
              Muted(text),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () =>
                    AppScope.of(context).scheduler.remove(obstacle),
                child: Text(button),
              ),
            ],
          ),
        ),
      );
}
