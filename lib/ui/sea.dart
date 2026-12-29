import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'palette.dart';

/// The shoreline. It drifts for a while when shown and then rests, so it does
/// not keep the screen busy.
class Waves extends StatefulWidget {
  const Waves({super.key});

  static const height = 56.0;

  @override
  State<Waves> createState() => _WavesState();
}

class _WavesState extends State<Waves> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (!_controller.isAnimating && _controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: const Size(double.infinity, Waves.height),
      painter: _WavesPainter(
        CurvedAnimation(parent: _controller, curve: Curves.easeOut),
        back: Color.lerp(context.colors.background, context.colors.main, 0.55)!,
        front: context.colors.soft,
      ),
    ),
  );
}

class _WavesPainter extends CustomPainter {
  _WavesPainter(this.progress, {required this.back, required this.front})
    : super(repaint: progress);

  final Animation<double> progress;
  final Color back;
  final Color front;

  @override
  void paint(Canvas canvas, Size size) {
    void wave(Color color, double top, double phase, double length) {
      final path = Path()..moveTo(0, size.height + 1);
      for (var x = 0.0; x <= size.width + 4; x += 4) {
        path.lineTo(x, top + 9 * sin(2 * pi * x / length + phase));
      }
      path
        ..lineTo(size.width + 4, size.height + 1)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }

    final t = progress.value * 2 * pi;
    wave(back, 14, 1 - t, 300);
    wave(front, 32, 2 + t * 1.5, 380);
  }

  @override
  bool shouldRepaint(_WavesPainter old) =>
      old.back != back || old.front != front;
}
