import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 1. GLOBAL / LOGIN SCREEN ELECTRIC TAP SPARK OVERLAY
/// Wraps any screen (or the entire app) so every tap triggers a high-voltage
/// plasma spark burst without blocking buttons or text fields.
class ElectricSparkOverlay extends StatefulWidget {
  final Widget child;
  final Color sparkColor;
  final Color secondaryColor;

  const ElectricSparkOverlay({
    super.key,
    required this.child,
    this.sparkColor = const Color(0xFF00E5FF),
    this.secondaryColor = const Color(0xFFFFB703),
  });

  @override
  State<ElectricSparkOverlay> createState() => _ElectricSparkOverlayState();
}

class _ElectricSparkOverlayState extends State<ElectricSparkOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ticker;
  final List<_SparkBurst> _bursts = [];
  final math.Random _rng = math.Random();

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_onTick);
  }

  void _onTick() {
    if (_bursts.isEmpty) {
      _ticker.stop();
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    _bursts.removeWhere((b) => now - b.createdAtMs > b.durationMs);
    if (_bursts.isEmpty) {
      _ticker.stop();
    }
    if (mounted) setState(() {});
  }

  void _spawnBurst(Offset localPosition) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final bolts = <_LightningBolt>[];
    const boltCount = 7;

    for (int i = 0; i < boltCount; i++) {
      final baseAngle =
          (2 * math.pi * i / boltCount) + (_rng.nextDouble() - 0.5) * 0.45;
      final length = 26.0 + _rng.nextDouble() * 28.0;
      const segments = 4;
      final points = <Offset>[Offset.zero];

      for (int s = 1; s <= segments; s++) {
        final t = s / segments;
        final jitter = (s == segments) ? 0.0 : (_rng.nextDouble() - 0.5) * 14.0;
        final perpAngle = baseAngle + math.pi / 2;
        final px =
            math.cos(baseAngle) * length * t + math.cos(perpAngle) * jitter;
        final py =
            math.sin(baseAngle) * length * t + math.sin(perpAngle) * jitter;
        points.add(Offset(px, py));
      }

      bolts.add(
        _LightningBolt(
          points: points,
          useSecondary: i % 3 == 0,
          thickness: 1.4 + _rng.nextDouble() * 1.1,
        ),
      );
    }

    _bursts.add(
      _SparkBurst(
        origin: localPosition,
        createdAtMs: now,
        durationMs: 420,
        bolts: bolts,
      ),
    );

    if (!_ticker.isAnimating) {
      _ticker.repeat();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) => _spawnBurst(event.localPosition),
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (_bursts.isNotEmpty)
            IgnorePointer(
              child: CustomPaint(
                painter: _ElectricSparkPainter(
                  bursts: List<_SparkBurst>.from(_bursts),
                  nowMs: DateTime.now().millisecondsSinceEpoch,
                  primaryColor: widget.sparkColor,
                  secondaryColor: widget.secondaryColor,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SparkBurst {
  final Offset origin;
  final int createdAtMs;
  final int durationMs;
  final List<_LightningBolt> bolts;

  _SparkBurst({
    required this.origin,
    required this.createdAtMs,
    required this.durationMs,
    required this.bolts,
  });
}

class _LightningBolt {
  final List<Offset> points;
  final bool useSecondary;
  final double thickness;

  _LightningBolt({
    required this.points,
    required this.useSecondary,
    required this.thickness,
  });
}

class _ElectricSparkPainter extends CustomPainter {
  final List<_SparkBurst> bursts;
  final int nowMs;
  final Color primaryColor;
  final Color secondaryColor;

  _ElectricSparkPainter({
    required this.bursts,
    required this.nowMs,
    required this.primaryColor,
    required this.secondaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final burst in bursts) {
      final rawProgress =
          ((nowMs - burst.createdAtMs) / burst.durationMs).clamp(0.0, 1.0);
      final ease = Curves.easeOutCubic.transform(rawProgress);
      final alpha = (1.0 - rawProgress).clamp(0.0, 1.0);

      // Glowing plasma core at tap point
      final corePaint = Paint()
        ..color = primaryColor.withValues(alpha: alpha * 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawCircle(burst.origin, 14 * (1 - rawProgress * 0.4), corePaint);

      final hotCore = Paint()
        ..color = Colors.white.withValues(alpha: alpha * 0.9);
      canvas.drawCircle(burst.origin, 3.2 * (1 - rawProgress), hotCore);

      // Branching lightning bolts
      for (final bolt in burst.bolts) {
        if (bolt.points.length < 2) continue;
        final color = bolt.useSecondary ? secondaryColor : primaryColor;
        final path = Path()..moveTo(burst.origin.dx, burst.origin.dy);

        for (int i = 1; i < bolt.points.length; i++) {
          final pt = burst.origin + (bolt.points[i] * (0.35 + 0.75 * ease));
          path.lineTo(pt.dx, pt.dy);
        }

        final glowPaint = Paint()
          ..color = color.withValues(alpha: alpha * 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = bolt.thickness * 3.0
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
        canvas.drawPath(path, glowPaint);

        final crispPaint = Paint()
          ..color = Color.lerp(color, Colors.white, 0.55)!
              .withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = bolt.thickness
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(path, crispPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ElectricSparkPainter oldDelegate) => true;
}

/// 2. V5 FROSTED GLASS LIQUID-MORPHING NAVIGATION BAR WITH ELECTRIC ARCS
class ElectricNavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const ElectricNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}

class ElectricGlassNavBar extends StatefulWidget {
  final List<ElectricNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Color accentColor;
  final Color surfaceColor;
  final Color textPrimary;
  final Color textSecondary;
  final bool isDark;

  const ElectricGlassNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.accentColor,
    required this.surfaceColor,
    required this.textPrimary,
    required this.textSecondary,
    required this.isDark,
  });

  @override
  State<ElectricGlassNavBar> createState() => _ElectricGlassNavBarState();
}

class _ElectricGlassNavBarState extends State<ElectricGlassNavBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _arcController;

  @override
  void initState() {
    super.initState();
    _arcController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    )..forward();
  }

  @override
  void didUpdateWidget(covariant ElectricGlassNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _arcController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _arcController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Container(
      color: Colors.transparent,
      padding: EdgeInsets.fromLTRB(14, 2, 14, bottomInset > 0 ? bottomInset : 10),
      child: SizedBox(
        height: 82,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: widget.selectedIndex.toDouble()),
          duration: const Duration(milliseconds: 360),
          curve: Curves.easeOutCubic,
          builder: (context, animatedPos, _) {
            return AnimatedBuilder(
              animation: _arcController,
              builder: (context, _) {
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Frosted Glass Backdrop + Liquid Morphing Dome + Spotlight Cone
                    Positioned.fill(
                      child: ClipPath(
                        clipper: _GlassPillClipper(
                          itemCount: widget.items.length,
                          activePosition: animatedPos,
                        ),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                          child: CustomPaint(
                            painter: _GlassMorphBarPainter(
                              itemCount: widget.items.length,
                              activePosition: animatedPos,
                              arcProgress: _arcController.value,
                              accentColor: widget.accentColor,
                              surfaceColor: widget.surfaceColor,
                              isDark: widget.isDark,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Interactive Tab Destinations
                    Row(
                      children: List.generate(widget.items.length, (index) {
                        final item = widget.items[index];
                        final isSelected = index == widget.selectedIndex;
                        final proximity =
                            (1.0 - (animatedPos - index).abs()).clamp(0.0, 1.0);

                        return Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              widget.onDestinationSelected(index);
                            },
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Transform.translate(
                                  offset: Offset(0, -10.0 * proximity),
                                  child: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: proximity > 0.15
                                          ? RadialGradient(
                                              colors: [
                                                widget.accentColor.withValues(
                                                    alpha: 0.34 * proximity),
                                                widget.accentColor.withValues(
                                                    alpha: 0.08 * proximity),
                                              ],
                                            )
                                          : null,
                                      border: proximity > 0.25
                                          ? Border.all(
                                              color: widget.accentColor
                                                  .withValues(
                                                      alpha: 0.75 * proximity),
                                              width: 1.3,
                                            )
                                          : null,
                                      boxShadow: proximity > 0.3
                                          ? [
                                              BoxShadow(
                                                color: widget.accentColor
                                                    .withValues(
                                                        alpha: 0.42 * proximity),
                                                blurRadius: 14,
                                                spreadRadius: 1,
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: Icon(
                                      isSelected
                                          ? item.selectedIcon
                                          : item.icon,
                                      size: 21 + (2.0 * proximity),
                                      color: Color.lerp(
                                        widget.textSecondary,
                                        widget.accentColor,
                                        proximity,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: isSelected
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                    letterSpacing: 0.2,
                                    color: Color.lerp(
                                      widget.textSecondary,
                                      widget.textPrimary,
                                      proximity,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

Path _buildLiquidGlassPath(Size size, int itemCount, double activePosition) {
  const topY = 16.0;
  final bodyHeight = size.height - topY;
  final radius = bodyHeight / 2;
  final slotWidth = size.width / itemCount;
  final rawCenterX = (activePosition + 0.5) * slotWidth;
  final safeMin = radius + 24;
  final safeMax = size.width - radius - 24;
  final centerX = safeMax > safeMin
      ? rawCenterX.clamp(safeMin, safeMax)
      : size.width / 2;

  const bumpHalfWidth = 34.0;
  const bumpPeakY = 2.0;

  final path = Path();
  path.moveTo(radius, topY);

  // Left straight segment up to liquid dome
  path.lineTo(centerX - bumpHalfWidth, topY);

  // Smooth liquid-glass dome rising above active tab
  path.cubicTo(
    centerX - bumpHalfWidth * 0.55,
    topY,
    centerX - bumpHalfWidth * 0.45,
    bumpPeakY,
    centerX,
    bumpPeakY,
  );
  path.cubicTo(
    centerX + bumpHalfWidth * 0.45,
    bumpPeakY,
    centerX + bumpHalfWidth * 0.55,
    topY,
    centerX + bumpHalfWidth,
    topY,
  );

  // Right straight segment + right pill cap
  path.lineTo(size.width - radius, topY);
  path.arcToPoint(
    Offset(size.width - radius, size.height),
    radius: Radius.circular(radius),
    clockwise: true,
  );

  // Bottom edge + left pill cap
  path.lineTo(radius, size.height);
  path.arcToPoint(
    Offset(radius, topY),
    radius: Radius.circular(radius),
    clockwise: true,
  );

  path.close();
  return path;
}

class _GlassPillClipper extends CustomClipper<Path> {
  final int itemCount;
  final double activePosition;

  _GlassPillClipper({
    required this.itemCount,
    required this.activePosition,
  });

  @override
  Path getClip(Size size) =>
      _buildLiquidGlassPath(size, itemCount, activePosition);

  @override
  bool shouldReclip(covariant _GlassPillClipper oldClipper) =>
      oldClipper.activePosition != activePosition ||
      oldClipper.itemCount != itemCount;
}

class _GlassMorphBarPainter extends CustomPainter {
  final int itemCount;
  final double activePosition;
  final double arcProgress;
  final Color accentColor;
  final Color surfaceColor;
  final bool isDark;

  _GlassMorphBarPainter({
    required this.itemCount,
    required this.activePosition,
    required this.arcProgress,
    required this.accentColor,
    required this.surfaceColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final path = _buildLiquidGlassPath(size, itemCount, activePosition);
    final slotWidth = size.width / itemCount;
    final centerX = (activePosition + 0.5) * slotWidth;

    // 1. Frosted Glass Translucent Fill
    final glassFill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? [
                surfaceColor.withValues(alpha: 0.76),
                const Color(0xFF070D19).withValues(alpha: 0.88),
              ]
            : [
                Colors.white.withValues(alpha: 0.82),
                surfaceColor.withValues(alpha: 0.90),
              ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, glassFill);

    // 2. Glowing V5 Spotlight Cone beneath the active dome
    final conePath = Path()
      ..moveTo(centerX - 18, 12)
      ..lineTo(centerX + 18, 12)
      ..lineTo(centerX + 44, size.height)
      ..lineTo(centerX - 44, size.height)
      ..close();

    final conePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          accentColor.withValues(alpha: 0.34),
          accentColor.withValues(alpha: 0.04),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(centerX - 44, 10, 88, size.height - 10));
    canvas.drawPath(conePath, conePaint);

    // 3. Glass Rim Highlight + Accent Glow Border
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..shader = RadialGradient(
        center: Alignment((centerX / size.width) * 2 - 1, -0.8),
        radius: 0.85,
        colors: [
          accentColor.withValues(alpha: 0.95),
          (isDark ? Colors.white : accentColor).withValues(alpha: 0.24),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, rimPaint);

    // 4. Electric Arc Discharge around Active Orb on Tab Tap
    if (arcProgress < 1.0) {
      final sparkAlpha = (1.0 - arcProgress).clamp(0.0, 1.0);
      final orbCenter = Offset(centerX, 28);
      final rng = math.Random((activePosition * 100).round() + 7);

      for (int i = 0; i < 6; i++) {
        final angle = (math.pi * 2 * i / 6) + arcProgress * 1.4;
        final rStart = 18.0;
        final rEnd = 26.0 + 14.0 * arcProgress;
        final midAngle = angle + (rng.nextDouble() - 0.5) * 0.45;

        final p1 = orbCenter +
            Offset(math.cos(angle) * rStart, math.sin(angle) * rStart);
        final p2 = orbCenter +
            Offset(math.cos(midAngle) * ((rStart + rEnd) / 2),
                math.sin(midAngle) * ((rStart + rEnd) / 2));
        final p3 =
            orbCenter + Offset(math.cos(angle) * rEnd, math.sin(angle) * rEnd);

        final arcPath = Path()
          ..moveTo(p1.dx, p1.dy)
          ..lineTo(p2.dx, p2.dy)
          ..lineTo(p3.dx, p3.dy);

        final arcPaint = Paint()
          ..color = Colors.white.withValues(alpha: sparkAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(arcPath, arcPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GlassMorphBarPainter oldDelegate) => true;
}

/// 3. FROSTED GLASS ACTION BUTTON WITH ELECTRIC RIM GLOW (FOR LOGIN SCREEN)
class ElectricGlassButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final IconData icon;
  final String label;
  final Color accentColor;
  final Color textColor;
  final Color surfaceColor;
  final bool isPrimary;
  final bool isLoading;

  const ElectricGlassButton({
    super.key,
    required this.onPressed,
    required this.icon,
    required this.label,
    required this.accentColor,
    required this.textColor,
    required this.surfaceColor,
    this.isPrimary = false,
    this.isLoading = false,
  });

  @override
  State<ElectricGlassButton> createState() => _ElectricGlassButtonState();
}

class _ElectricGlassButtonState extends State<ElectricGlassButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.isLoading
          ? null
          : () {
              HapticFeedback.lightImpact();
              widget.onPressed?.call();
            },
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: widget.isPrimary
                    ? LinearGradient(
                        colors: [
                          widget.accentColor,
                          Color.lerp(widget.accentColor, Colors.white, 0.22)!,
                        ],
                      )
                    : LinearGradient(
                        colors: [
                          widget.surfaceColor.withValues(alpha: 0.72),
                          widget.accentColor.withValues(
                              alpha: _pressed ? 0.22 : 0.08),
                        ],
                      ),
                border: Border.all(
                  color: widget.accentColor.withValues(
                      alpha: widget.isPrimary ? 0.95 : (_pressed ? 0.9 : 0.42)),
                  width: widget.isPrimary ? 1.5 : 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.accentColor.withValues(
                        alpha: widget.isPrimary ? 0.35 : (_pressed ? 0.3 : 0.1)),
                    blurRadius: _pressed ? 18 : 12,
                    spreadRadius: _pressed ? 1 : 0,
                  ),
                ],
              ),
              child: widget.isLoading
                  ? const Center(
                      child: SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Color(0xFF061018),
                        ),
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          widget.icon,
                          size: 20,
                          color: widget.isPrimary
                              ? const Color(0xFF061018)
                              : widget.accentColor,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            widget.label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: widget.isPrimary
                                  ? const Color(0xFF061018)
                                  : widget.textColor,
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}