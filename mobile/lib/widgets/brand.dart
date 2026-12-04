import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../services/api.dart';
import '../services/branding.dart';
import '../theme.dart';

/// The company logo (set by the admin) on a white tile, or the Arrivo "A" on a frosted square.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: Branding.logoUrl,
      builder: (context, url, _) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: url == null ? _letter() : _logo(url),
      ),
    );
  }

  Widget _logo(String url) => Container(
        key: ValueKey(url),
        height: size,
        constraints: BoxConstraints(maxWidth: size * 3),
        padding: EdgeInsets.all(size * 0.1),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(size * 0.25)),
        child: Image.network(Api.link(url), fit: BoxFit.contain, errorBuilder: (_, _, _) => _letter()),
      );

  Widget _letter() => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(size * 0.3),
          border: Border.all(color: Colors.white24),
        ),
        child: Text(
          'A',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.45),
        ),
      );
}

/// The brand gradient with soft circles of light drifting slowly behind [child].
class GradientBackdrop extends StatefulWidget {
  const GradientBackdrop({super.key, required this.child, this.borderRadius});

  final Widget child;
  final BorderRadius? borderRadius;

  @override
  State<GradientBackdrop> createState() => _GradientBackdropState();
}

class _GradientBackdropState extends State<GradientBackdrop> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(seconds: 18))..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: widget.borderRadius ?? BorderRadius.zero,
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.headerGradient),
        child: Stack(children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => CustomPaint(painter: _BlobPainter(_controller.value)),
            ),
          ),
          widget.child,
        ]),
      ),
    );
  }
}

class _BlobPainter extends CustomPainter {
  _BlobPainter(this.t);

  final double t; // 0..1, loops

  @override
  void paint(Canvas canvas, Size size) {
    final angle = t * 2 * math.pi;
    void blob(double cx, double cy, double radius, double phase, Color color) {
      final center = Offset(
        size.width * cx + math.cos(angle + phase) * 28,
        size.height * cy + math.sin(angle + phase) * 22,
      );
      canvas.drawCircle(center, radius, Paint()..color = color);
    }

    blob(0.85, 0.15, size.shortestSide * 0.45, 0, Colors.white.withValues(alpha: 0.07));
    blob(0.10, 0.75, size.shortestSide * 0.35, 2.1, const Color(0xFFA78BFA).withValues(alpha: 0.18));
    blob(0.55, 0.95, size.shortestSide * 0.25, 4.2, Colors.white.withValues(alpha: 0.05));
  }

  @override
  bool shouldRepaint(_BlobPainter old) => old.t != t;
}

/// Full-screen branded loading view (app start).
class SplashView extends StatefulWidget {
  const SplashView({super.key});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GradientBackdrop(
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ScaleTransition(
              scale: Tween(begin: 0.92, end: 1.06).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
              child: const BrandLogo(size: 76),
            ),
            const SizedBox(height: 18),
            const Text('Arrivo',
                style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
          ]),
        ),
      ),
    );
  }
}
