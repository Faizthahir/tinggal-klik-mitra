// lib/features/splash/splash_screen.dart
//
// Layar loading awal Tinggal Klik Mitra (animasi ±5 detik):
//  1. Tameng tergambar garis demi garis, lalu terisi putih.
//  2. Rumah tergambar di dalamnya, lubang kunci muncul.
//  3. Kursor mint meluncur masuk dan "klik" (riak ganda) disertai kilau.
//  4. Logo bergeser ke kiri, tulisan muncul rata kiri:
//        Tinggal Klik
//        Mitra
//  5. Bar loading, lalu pindah ke /masuk atau /dashboard sesuai sesi.
//
// Sesi dibaca dari AuthProvider agar sesuai dengan konfigurasi aplikasi.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../domain/providers/auth_provider.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  static const _mint = Color(0xFF7EE2B8);

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5000),
    );
    _run();
  }

  Future<void> _run() async {
    final auth = context.read<AuthProvider>();
    final animation = _c.forward().orCancel;
    try {
      await Future.wait<void>([animation, _waitForSession(auth)]);
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    context.go(auth.isAuthenticated ? '/dashboard' : '/masuk');
  }

  Future<void> _waitForSession(AuthProvider auth) {
    if (auth.sessionRestored) return Future<void>.value();
    final restored = Completer<void>();
    late VoidCallback listener;
    listener = () {
      if (!auth.sessionRestored || restored.isCompleted) return;
      auth.removeListener(listener);
      restored.complete();
    };
    auth.addListener(listener);
    listener();
    return restored.future;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations && !_c.isCompleted) {
      _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // Progres 0..1 dalam rentang waktu [a, b] dengan kurva.
  double _seg(double t, double a, double b, [Curve curve = Curves.easeOut]) {
    final v = ((t - a) / (b - a)).clamp(0.0, 1.0);
    return curve.transform(v);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF16382F), Color(0xFF2F6B5E), Color(0xFF3D8A73)],
            stops: [0, .62, 1],
          ),
        ),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;

            // Posisi logo: besar di tengah, lalu bergeser ke kiri.
            final move = _seg(t, .44, .58, Curves.easeInOutCubic);
            final markScale = 1.6 - .6 * move;
            final markDx = 103 * (1 - move);

            final line1 = _seg(t, .50, .60, Curves.easeOutCubic);
            final line2 = _seg(t, .54, .64, Curves.easeOutCubic);
            final barIn = _seg(t, .52, .58);
            final bar = _seg(t, .58, .90, Curves.easeInOut);
            final glow = _seg(t, 0, .4) * (1 - .6 * _seg(t, .4, .6));

            return Stack(
              children: [
                // Cahaya mint di belakang logo
                Center(
                  child: Opacity(
                    opacity: glow.clamp(0, 1),
                    child: Container(
                      width: 520,
                      height: 520,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(colors: [
                          Color(0x597EE2B8),
                          Color(0x007EE2B8),
                        ], stops: [
                          0,
                          .65
                        ]),
                      ),
                    ),
                  ),
                ),

                // Logo + tulisan rata kiri
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.translate(
                        offset: Offset(markDx, 0),
                        child: Transform.scale(
                          scale: markScale,
                          child: SizedBox(
                            width: 112,
                            height: 112,
                            child: CustomPaint(
                              painter: _LogoPainter(
                                shieldDraw: _seg(t, 0, .13, Curves.easeOut),
                                shieldFill: _seg(t, .09, .15),
                                houseDraw: _seg(t, .08, .19, Curves.easeOut),
                                houseFill: _seg(t, .16, .22),
                                key: _seg(t, .21, .27, Curves.easeOutBack),
                                cursor: _seg(t, .26, .34, Curves.easeInOut),
                                click: _seg(t, .34, .39),
                                ripple1: _seg(t, .35, .47),
                                ripple2: _seg(t, .38, .50),
                                shine: _seg(t, .40, .50, Curves.easeInOut),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Line('Tinggal Klik', Colors.white, line1),
                          _Line('Mitra', _mint, line2),
                        ],
                      ),
                    ],
                  ),
                ),

                // Bar loading
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 84,
                  child: Opacity(
                    opacity: barIn,
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: SizedBox(
                            width: 120,
                            height: 4,
                            child: LinearProgressIndicator(
                              value: bar,
                              backgroundColor: Colors.white24,
                              valueColor: const AlwaysStoppedAnimation(_mint),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text('Menyiapkan aplikasi',
                            style: TextStyle(
                                fontSize: 13, color: Color(0xFFDDEBE5))),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Satu baris tulisan yang naik dari bawah (efek tertutup masker).
class _Line extends StatelessWidget {
  const _Line(this.text, this.color, this.p);
  final String text;
  final Color color;
  final double p;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Transform.translate(
        offset: Offset(0, 40 * (1 - p)),
        child: Opacity(
          opacity: p.clamp(0, 1),
          child: Text(
            text,
            textAlign: TextAlign.left,
            style: TextStyle(
              fontSize: 34,
              height: 1.1,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.8,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

/// Menggambar logo di kanvas 512x512, diskalakan ke ukuran widget.
class _LogoPainter extends CustomPainter {
  _LogoPainter({
    required this.shieldDraw,
    required this.shieldFill,
    required this.houseDraw,
    required this.houseFill,
    required this.key,
    required this.cursor,
    required this.click,
    required this.ripple1,
    required this.ripple2,
    required this.shine,
  });

  final double shieldDraw, shieldFill, houseDraw, houseFill;
  final double key, cursor, click, ripple1, ripple2, shine;

  static const _green = Color(0xFF2F6B5E);
  static const _dark = Color(0xFF1F4A41);
  static const _mint = Color(0xFF7EE2B8);

  static Path get _shield => Path()
    ..moveTo(256, 80)
    ..lineTo(400, 132)
    ..lineTo(400, 262)
    ..cubicTo(400, 348, 338, 402, 256, 432)
    ..cubicTo(174, 402, 112, 348, 112, 262)
    ..lineTo(112, 132)
    ..close();

  static Path get _house => Path()
    ..moveTo(256, 168)
    ..lineTo(350, 250)
    ..lineTo(350, 340)
    ..arcToPoint(const Offset(336, 354), radius: const Radius.circular(14))
    ..lineTo(176, 354)
    ..arcToPoint(const Offset(162, 340), radius: const Radius.circular(14))
    ..lineTo(162, 250)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 512, size.height / 512);

    // 1. Tameng: garis tergambar, lalu terisi putih
    _fillStroke(canvas, _shield, Colors.white, 16, shieldFill);
    _drawOn(canvas, _shield, _mint, 10, shieldDraw, fadeOut: shieldFill);

    // 2. Rumah
    _fillStroke(canvas, _house, _green, 16, houseFill);
    _drawOn(canvas, _house, _dark, 10, houseDraw, fadeOut: houseFill);

    // 3. Lubang kunci
    if (key > 0) {
      canvas.save();
      canvas.translate(228, 300);
      canvas.scale(.2 + .8 * key);
      canvas.translate(-228, -300);
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: key.clamp(0, 1).toDouble());
      canvas.drawCircle(const Offset(230, 280), 15, paint);
      canvas.drawPath(
        Path()
          ..moveTo(222, 290)
          ..lineTo(217, 334)
          ..lineTo(243, 334)
          ..lineTo(238, 290)
          ..close(),
        paint,
      );
      canvas.restore();
    }

    // 4. Kilau menyapu tameng
    if (shine > 0 && shine < 1) {
      canvas.save();
      canvas.clipPath(_shield);
      final x = -90 + 560 * shine;
      canvas.translate(x, 0);
      canvas.rotate(20 * math.pi / 180);
      canvas.drawRect(
        const Rect.fromLTWH(0, -100, 70, 640),
        Paint()
          ..shader = const LinearGradient(colors: [
            Color(0x007EE2B8),
            Color(0xBF7EE2B8),
            Color(0x007EE2B8),
          ]).createShader(const Rect.fromLTWH(0, 0, 70, 1)),
      );
      canvas.restore();
    }

    // 5. Dua riak saat klik
    _ripple(canvas, ripple1, _mint, 8, 4.5);
    _ripple(canvas, ripple2, Colors.white, 5, 6);

    // 6. Kursor meluncur masuk, menekan saat klik
    if (cursor > 0) {
      canvas.save();
      final slide = 80 * (1 - cursor);
      canvas.translate(slide, slide);
      final press = 1 - .16 * math.sin(math.pi * click);
      canvas.translate(276, 288);
      canvas.scale(press);
      canvas.translate(-276, -288);
      final p = Path()
        ..moveTo(276, 288)
        ..lineTo(276, 394)
        ..lineTo(304, 369)
        ..lineTo(322, 410)
        ..lineTo(346, 399)
        ..lineTo(327, 361)
        ..lineTo(364, 357)
        ..close();
      final a = cursor.clamp(0.0, 1.0).toDouble();
      canvas.drawPath(
        p,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFB6F5DC).withValues(alpha: a),
              const Color(0xFF5FD3A4).withValues(alpha: a),
            ],
          ).createShader(const Rect.fromLTWH(276, 288, 90, 122)),
      );
      canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeJoin = StrokeJoin.round
          ..color = _dark.withValues(alpha: a),
      );
      canvas.restore();
    }

    canvas.restore();
  }

  void _ripple(Canvas c, double p, Color color, double w, double grow) {
    if (p <= 0 || p >= 1) return;
    c.drawCircle(
      const Offset(276, 290),
      26 * (.4 + grow * p),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..color = color.withValues(alpha: .9 * (1 - p)),
    );
  }

  /// Menggambar garis secara bertahap mengikuti panjang path.
  void _drawOn(Canvas c, Path path, Color color, double w, double p,
      {double fadeOut = 0}) {
    if (p <= 0 || fadeOut >= 1) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 1 - fadeOut);
    for (final m in path.computeMetrics()) {
      c.drawPath(m.extractPath(0, m.length * p), paint);
    }
  }

  void _fillStroke(Canvas c, Path p, Color color, double w, double opacity) {
    if (opacity <= 0) return;
    final col = color.withValues(
      alpha: opacity.clamp(0.0, 1.0).toDouble(),
    );
    c.drawPath(p, Paint()..color = col);
    c.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeJoin = StrokeJoin.round
        ..color = col,
    );
  }

  @override
  bool shouldRepaint(covariant _LogoPainter o) =>
      o.shieldDraw != shieldDraw ||
      o.shieldFill != shieldFill ||
      o.houseDraw != houseDraw ||
      o.houseFill != houseFill ||
      o.key != key ||
      o.cursor != cursor ||
      o.click != click ||
      o.ripple1 != ripple1 ||
      o.ripple2 != ripple2 ||
      o.shine != shine;
}
