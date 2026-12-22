// lib/widgets/glass_panel.dart
//
// Tấm kính tự đổi chất liệu theo hệ điều hành:
//  - iPhone  -> "Liquid Glass": mờ sâu + tăng bão hoà màu nền phía sau, vệt
//    bóng cong phía trên, viền sáng khúc xạ (sáng góc trên-trái, mờ dần).
//  - Android -> "Soft Glass": kính mờ sữa, viền mảnh đều, bóng đổ mềm loang
//    màu theo [tint] (kiểu Material You), không có vệt bóng gắt.
// Dùng chung cho thẻ trạng thái đơn và các nút/huy hiệu kính.

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

enum GlassStyle { liquid, soft }

GlassStyle get platformGlass =>
    defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS
        ? GlassStyle.liquid
        : GlassStyle.soft;

/// Ma trận tăng bão hoà màu (Liquid Glass làm màu phía sau "rực" hơn).
const List<double> _saturate = <double>[
  1.28, -0.22, -0.06, 0, 0, //
  -0.08, 1.14, -0.06, 0, 0, //
  -0.08, -0.22, 1.30, 0, 0, //
  0, 0, 0, 1, 0, //
];

class GlassPanel extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;

  /// Màu ám của kính (màu trạng thái đơn...). null = kính trung tính.
  final Color? tint;
  final GlassStyle? style;

  const GlassPanel({
    super.key,
    required this.child,
    this.radius = 26,
    this.padding = const EdgeInsets.all(18),
    this.tint,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // đổi Sáng/Tối -> vẽ lại
    final dark = AppColors.dark;
    final st = style ?? platformGlass;
    final t = tint;
    final br = BorderRadius.circular(radius);

    if (st == GlassStyle.liquid) {
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: br,
          boxShadow: [
            BoxShadow(
              color: (t ?? Colors.black).withValues(alpha: dark ? 0.35 : 0.22),
              blurRadius: 30,
              spreadRadius: -6,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: br,
          child: BackdropFilter(
            filter: ui.ImageFilter.compose(
              outer: ui.ImageFilter.blur(sigmaX: 26, sigmaY: 26),
              inner: const ColorFilter.matrix(_saturate),
            ),
            child: CustomPaint(
              foregroundPainter: _LiquidRimPainter(radius: radius, dark: dark),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: br,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.alphaBlend(
                          (t ?? Colors.white).withValues(alpha: 0.30),
                          Colors.white.withValues(alpha: dark ? 0.10 : 0.42)),
                      (t ?? Colors.white).withValues(alpha: dark ? 0.10 : 0.16),
                      Colors.white.withValues(alpha: dark ? 0.04 : 0.22),
                    ],
                    stops: const [0, 0.55, 1],
                  ),
                ),
                child: Padding(padding: padding, child: child),
              ),
            ),
          ),
        ),
      );
    }

    // Soft Glass (Android)
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        boxShadow: [
          BoxShadow(
            color: (t ?? Colors.black).withValues(alpha: dark ? 0.30 : 0.16),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: br,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: br,
              color: Color.alphaBlend(
                (t ?? Colors.white).withValues(alpha: dark ? 0.12 : 0.10),
                dark
                    ? Colors.white.withValues(alpha: 0.07)
                    : Colors.white.withValues(alpha: 0.62),
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: dark ? 0.14 : 0.55),
              ),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Viền + vệt bóng của Liquid Glass.
class _LiquidRimPainter extends CustomPainter {
  final double radius;
  final bool dark;
  _LiquidRimPainter({required this.radius, required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(rect.deflate(0.75), Radius.circular(radius));

    // Vệt bóng cong phía trên (ánh sáng đi qua mép kính).
    canvas.save();
    canvas.clipRRect(rr);
    final hl = Rect.fromLTWH(-size.width * 0.1, -size.height * 0.62,
        size.width * 1.2, size.height * 0.95);
    canvas.drawOval(
      hl,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: dark ? 0.16 : 0.38),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(hl),
    );
    canvas.restore();

    // Viền khúc xạ: sáng góc trên-trái, mờ giữa, hắt sáng nhẹ góc dưới-phải.
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: dark ? 0.55 : 0.95),
            Colors.white.withValues(alpha: dark ? 0.08 : 0.25),
            Colors.white.withValues(alpha: dark ? 0.30 : 0.60),
          ],
          stops: const [0, 0.5, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_LiquidRimPainter old) =>
      old.radius != radius || old.dark != dark;
}

/// Huy hiệu tròn kính có icon — dùng cho các chặng đơn.
class GlassOrb extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final bool filled;

  const GlassOrb({
    super.key,
    required this.icon,
    required this.color,
    this.size = 44,
    this.filled = true,
  });

  @override
  Widget build(BuildContext context) {
    final liquid = platformGlass == GlassStyle.liquid;
    final hsl = HSLColor.fromColor(color);
    final light = hsl.withLightness((hsl.lightness + 0.18).clamp(0.0, 1.0)).toColor();
    final deep = hsl.withLightness((hsl.lightness - 0.12).clamp(0.0, 1.0)).toColor();
    return AnimatedContainer(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: filled
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [light, color, deep],
              )
            : null,
        color: filled ? null : color.withValues(alpha: 0.10),
        border: Border.all(
          color: filled
              ? Colors.white.withValues(alpha: liquid ? 0.75 : 0.45)
              : color.withValues(alpha: 0.45),
          width: liquid ? 1.5 : 1,
        ),
        boxShadow: filled
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.45),
                  blurRadius: liquid ? 14 : 10,
                  offset: const Offset(0, 5),
                ),
              ]
            : null,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (filled && liquid)
            Positioned(
              top: size * 0.08,
              left: size * 0.18,
              right: size * 0.18,
              height: size * 0.34,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(size),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.55),
                      Colors.white.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          Icon(icon,
              size: size * 0.48,
              color: filled ? Colors.white : color.withValues(alpha: 0.75)),
        ],
      ),
    );
  }
}
