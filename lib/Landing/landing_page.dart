import 'dart:async';
import 'dart:math' as math;

import 'package:aral_project/Admin/admin_routing.dart';
import 'package:aral_project/Auth/role_auth_gate.dart';
import 'package:aral_project/Auth/staff_auth_service.dart';
import 'package:aral_project/StockKeeper/Step1Page/scan_product_page.dart';
import 'package:aral_project/StockKeeper/worker_routing.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

const kLandingBackground = Color(0xFFF6F1EA);
const kTextSecondary = Color(0xFF4A5260);
const kPeach = Color(0xFFFCE1D0);
const kPeachDeep = Color(0xFFF6D3BD);
const kBlueLight = Color(0xFFD6E3F7);
const kBlueLighter = Color(0xFFDCE7F5);
const kQrBlue = Color(0xFFC9D8EE);
const kPin = Color(0xFFE8976A);

const kLogoLight = Color(0xFFF7A35C);
const kLogoMid = Color(0xFFE06A2B);
const kLogoDeep = Color(0xFFB0461A);

const kSplashDuration = Duration(seconds: 3);

class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  Timer? _splashTimer;
  bool _navigating = false;

  @override
  void initState() {
    super.initState();
    _splashTimer = Timer(kSplashDuration, () {
      unawaited(_goNext());
    });
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    super.dispose();
  }

  Future<void> _goNext() async {
    if (!mounted || _navigating) return;
    _navigating = true;

    final authService = context.read<StaffAuthService>();

    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => RoleAuthGate(
          authService: authService,
          adminHome: const AdminRouting(),
          storekeeperHome: const WorkerRouting(
            title: 'Product Scanner',
            child: ScanProductPage(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: kLandingBackground,
      body: Stack(
        children: [
          const Positioned.fill(child: FloatingShapesBackground()),
          SafeArea(
            child: Center(
              child: Column(
                children: [
                  const Spacer(flex: 3),
                  const _SunriseLogo(),
                  const SizedBox(height: 20),
                  Text(
                    'ARAL Inventory',
                    style: textTheme.headlineMedium?.copyWith(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Scan. Store. Track.',
                    style: textTheme.bodyLarge?.copyWith(color: kTextSecondary),
                  ),
                  const SizedBox(height: 32),
                  const _SlowSpinner(),
                  const SizedBox(height: 12),
                  const Text(
                    'Preparing your workspace…',
                    style: TextStyle(fontSize: 13, color: kTextSecondary),
                  ),
                  const Spacer(flex: 4),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlowSpinner extends StatefulWidget {
  const _SlowSpinner();

  @override
  State<_SlowSpinner> createState() => _SlowSpinnerState();
}

class _SlowSpinnerState extends State<_SlowSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2500),
  )..repeat();

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _turn,
      child: const SizedBox(
        width: 28,
        height: 28,
        child: CircularProgressIndicator(
          value: 0.28,
          strokeWidth: 3,
          strokeCap: StrokeCap.round,
          color: AppTheme.secondaryColor,
          backgroundColor: Color(0x1FC2531C),
        ),
      ),
    );
  }
}

class _SunriseLogo extends StatelessWidget {
  const _SunriseLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: AppTheme.sunriseGradient,
        boxShadow: [
          BoxShadow(
            color: kLogoDeep.withValues(alpha: 0.45),
            offset: const Offset(0, 12),
            blurRadius: 24,
            spreadRadius: -8,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              top: -30,
              left: -14,
              child: Container(
                width: 124,
                height: 60,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const Icon(Icons.qr_code_scanner, size: 52, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

class ShapeSpec {
  const ShapeSpec({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.color,
    this.radius = 8,
    this.angle = 0,
    this.stripe = false,
    this.isCircle = false,
    this.child,
    this.floatY = 6,
    this.floatX = 0,
    this.speed = 1.0,
    this.phase = 0.0,
    this.opacity = 1.0,
  });

  final double left, top, width, height, radius, angle;
  final double floatY, floatX, speed, phase, opacity;
  final Color color;
  final bool stripe, isCircle;
  final Widget? child;
}

const _shapes = <ShapeSpec>[
  ShapeSpec(
    left: 32,
    top: 74,
    width: 101,
    height: 72,
    color: kPeach,
    angle: -14,
    stripe: true,
    floatY: 8,
    phase: 0.0,
  ),
  ShapeSpec(
    left: 216,
    top: 48,
    width: 92,
    height: 92,
    color: kBlueLight,
    isCircle: true,
    floatY: 6,
    speed: 0.8,
    phase: 0.3,
  ),
  ShapeSpec(
    left: 161,
    top: 189,
    width: 130,
    height: 20,
    color: kPeachDeep,
    radius: 10,
    angle: -8,
    floatX: 6,
    floatY: 3,
    phase: 0.6,
  ),
  ShapeSpec(
    left: 43,
    top: 224,
    width: 52,
    height: 52,
    color: Colors.transparent,
    angle: 12,
    floatY: 5,
    speed: 1.2,
    phase: 0.15,
    child: _QrCluster(),
  ),
  ShapeSpec(
    left: 291,
    top: 240,
    width: 84,
    height: 84,
    color: kBlueLighter,
    radius: 17,
    angle: 20,
    floatY: 7,
    phase: 0.45,
  ),
  ShapeSpec(
    left: 288,
    top: 154,
    width: 40,
    height: 40,
    color: Colors.transparent,
    angle: 10,
    floatY: 9,
    speed: 1.3,
    phase: 0.8,
    child: Icon(Icons.location_on_outlined, size: 40, color: kPin),
  ),
  ShapeSpec(
    left: 18,
    top: 322,
    width: 34,
    height: 34,
    color: kPeachDeep,
    isCircle: true,
    floatY: 5,
    speed: 1.1,
    phase: 0.35,
    opacity: 0.85,
  ),
  ShapeSpec(
    left: 302,
    top: 420,
    width: 40,
    height: 40,
    color: kBlueLighter,
    radius: 10,
    angle: -14,
    floatY: 6,
    speed: 0.9,
    phase: 0.65,
    opacity: 0.85,
  ),
  ShapeSpec(
    left: 14,
    top: 500,
    width: 64,
    height: 13,
    color: kPeachDeep,
    radius: 7,
    angle: 10,
    floatX: 5,
    floatY: 2,
    phase: 0.9,
    opacity: 0.85,
  ),
  ShapeSpec(
    left: -20,
    top: 576,
    width: 112,
    height: 81,
    color: kPeachDeep,
    angle: 16,
    stripe: true,
    floatY: 7,
    speed: 0.9,
    phase: 0.5,
  ),
  ShapeSpec(
    left: 259,
    top: 563,
    width: 63,
    height: 63,
    color: kPeach,
    isCircle: true,
    floatY: 6,
    speed: 1.1,
    phase: 0.2,
  ),
  ShapeSpec(
    left: 133,
    top: 621,
    width: 101,
    height: 17,
    color: kBlueLight,
    radius: 9,
    angle: 6,
    floatX: 5,
    floatY: 3,
    phase: 0.7,
  ),
];

class FloatingShapesBackground extends StatefulWidget {
  const FloatingShapesBackground({super.key});

  @override
  State<FloatingShapesBackground> createState() =>
      _FloatingShapesBackgroundState();
}

class _FloatingShapesBackgroundState extends State<FloatingShapesBackground>
    with TickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..forward();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _float.stop();
      _intro.value = 1.0;
    } else if (!_float.isAnimating) {
      _float.repeat();
    }
  }

  @override
  void dispose() {
    _float.dispose();
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, size) {
        final k = size.maxWidth / 360;
        final ky = size.maxHeight / 800;

        return AnimatedBuilder(
          animation: Listenable.merge([_float, _intro]),
          builder: (context, _) {
            final t = _float.value;
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (var i = 0; i < _shapes.length; i++)
                  _buildShape(_shapes[i], i, t, k, ky),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildShape(ShapeSpec s, int index, double t, double k, double ky) {
    final wave = 2 * math.pi * (t * s.speed + s.phase);
    final dx = math.sin(wave) * s.floatX;
    final dy = math.sin(wave) * s.floatY;

    final start = (index * 0.04).clamp(0.0, 0.5);
    final introT = Curves.easeOutCubic.transform(
      ((_intro.value - start) / (1 - start)).clamp(0.0, 1.0),
    );

    Widget shape = Container(
      width: s.width * k,
      height: s.height * k,
      decoration: s.child != null
          ? null
          : BoxDecoration(
              color: s.color,
              shape: s.isCircle ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: s.isCircle
                  ? null
                  : BorderRadius.circular(s.radius * k),
            ),
      child:
          s.child ??
          (s.stripe
              ? Align(
                  child: FractionallySizedBox(
                    widthFactor: 0.16,
                    heightFactor: 1,
                    child: ColoredBox(
                      color: Colors.white.withValues(alpha: 0.55),
                    ),
                  ),
                )
              : null),
    );
    if (s.child != null) shape = FittedBox(child: shape);

    return Positioned(
      left: s.left * k + dx,
      top: s.top * ky + dy,
      child: Opacity(
        opacity: introT * s.opacity,
        child: Transform.scale(
          scale: 0.94 + 0.06 * introT,
          child: Transform.rotate(angle: s.angle * math.pi / 180, child: shape),
        ),
      ),
    );
  }
}

class _QrCluster extends StatelessWidget {
  const _QrCluster();

  static const _pattern = [1, 0, 1, 1, 1, 0, 0, 1, 1];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 52,
      height: 52,
      child: GridView.count(
        crossAxisCount: 3,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          for (final on in _pattern)
            Container(
              decoration: BoxDecoration(
                color: on == 1 ? kQrBlue : Colors.transparent,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ],
      ),
    );
  }
}
