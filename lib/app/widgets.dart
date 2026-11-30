import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'theme.dart';

/// Rounded surface card with the theme outline (mockup "card").
class SrCard extends StatelessWidget {
  const SrCard({super.key, required this.child, this.padding = const EdgeInsets.all(16),
      this.color, this.onTap, this.border = true});
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final VoidCallback? onTap;
  final bool border;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(20);
    return Material(
      color: color ?? context.cs.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: border ? BorderSide(color: context.sr.outline) : BorderSide.none),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Small label above a section, e.g. "FIX THIS FIRST".
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: context.tt.labelSmall?.copyWith(color: color));
}

/// Pill with a score-band colour (green / amber / red).
class ScorePill extends StatelessWidget {
  const ScorePill({super.key, required this.label, this.colors, this.score});
  final String label;
  final ({Color fg, Color bg})? colors;
  final num? score;
  @override
  Widget build(BuildContext context) {
    final c = colors ?? context.sr.forScore(score);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(999)),
      child: Text(label,
          style: context.tt.labelMedium?.copyWith(color: c.fg, fontWeight: FontWeight.w700)),
    );
  }
}

/// Thin progress bar in a score colour (or the AI gradient).
class SrBar extends StatelessWidget {
  const SrBar({super.key, required this.value, this.color, this.gradient = false, this.height = 6});
  final double value; // 0..1
  final Color? color;
  final bool gradient;
  final double height;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Container(
          height: height,
          color: context.sr.surface2,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: value.clamp(0, 1).toDouble(),
            child: Container(
              decoration: BoxDecoration(
                  color: gradient ? null : (color ?? context.cs.primary),
                  gradient: gradient ? SrColors.ai : null,
                  borderRadius: BorderRadius.circular(height)),
            ),
          ),
        ),
      );
}

/// Overall score inside a gradient ring that fills to the score (mockup report header).
class ScoreRing extends StatelessWidget {
  const ScoreRing({super.key, required this.score, this.size = 132, this.label = 'OVERALL'});
  final num? score;
  final double size;
  final String label;
  @override
  Widget build(BuildContext context) {
    final v = ((score ?? 0) / 100).clamp(0, 1).toDouble();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: v),
      duration: MediaQuery.of(context).disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(t, context.sr.surface2),
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(score == null ? '–' : '${(t * 100).round()}',
                  style: context.tt.displayMedium?.copyWith(fontSize: size * .3)),
              const SizedBox(height: 2),
              Text(label, style: context.tt.labelSmall),
            ]),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.track);
  final double value;
  final Color track;
  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 11.0;
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    canvas.drawArc(r, 0, math.pi * 2, false,
        Paint()..color = track..style = PaintingStyle.stroke..strokeWidth = stroke);
    if (value <= 0) return;
    final paint = Paint()
      ..shader = const SweepGradient(
              colors: [...SrColors.aiStops, Color(0xFF7C4DFF)], transform: GradientRotation(-math.pi / 2))
          .createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value, false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.track != track;
}

/// A short confetti burst (about 1 s) for an improved score. Skipped when the phone's
/// "remove animations" setting is on.
class Celebration extends StatefulWidget {
  const Celebration({super.key, required this.child, required this.active});
  final Widget child;
  final bool active;
  @override
  State<Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<Celebration> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
  final _rng = math.Random(7);
  late final _bits = List.generate(18, (i) => (
        angle: _rng.nextDouble() * math.pi * 2,
        dist: 50 + _rng.nextDouble() * 60,
        color: [...SrColors.aiStops, const Color(0xFF4ADE80)][i % 4],
        rot: _rng.nextDouble() * 6,
      ));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.active && !MediaQuery.of(context).disableAnimations && !_c.isAnimating &&
        _c.value == 0) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, alignment: Alignment.center,
          children: [
        widget.child,
        AnimatedBuilder(
          animation: _c,
          builder: (_, __) {
            if (_c.value == 0 || _c.value == 1) return const SizedBox.shrink();
            final t = Curves.easeOutCubic.transform(_c.value);
            return IgnorePointer(
              child: Stack(clipBehavior: Clip.none, children: [
                for (final b in _bits)
                  Transform.translate(
                    offset: Offset(math.cos(b.angle) * b.dist * t, math.sin(b.angle) * b.dist * t + 30 * t * t),
                    child: Transform.rotate(
                      angle: b.rot * t,
                      child: Opacity(
                        opacity: (1 - _c.value).clamp(0, 1),
                        child: Container(width: 7, height: 7,
                            decoration: BoxDecoration(color: b.color, borderRadius: BorderRadius.circular(2))),
                      ),
                    ),
                  ),
              ]),
            );
          },
        ),
      ]);
}

/// Custom in-repo SVG illustration, recoloured to the current theme: the files use
/// placeholder colours (#5B47E0 primary, #ECE9FD soft, #FFFFFE surface, #2B2440 text,
/// #241C38 ink) that
/// are swapped for the light or dark values, so one file works in both themes.
class Illustration extends StatelessWidget {
  const Illustration(this.name, {super.key, this.height});
  final String name;
  final double? height;

  static final _cache = <String, Future<String>>{};

  static String _hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  @override
  Widget build(BuildContext context) {
    final raw = _cache[name] ??= rootBundle.loadString('assets/illustrations/$name.svg');
    final dark = Theme.of(context).brightness == Brightness.dark;
    return FutureBuilder<String>(
      future: raw,
      builder: (context, snap) {
        if (!snap.hasData) return SizedBox(height: height);
        final svg = snap.data!
            .replaceAll('#5B47E0', _hex(context.cs.primary))
            .replaceAll('#ECE9FD', _hex(context.sr.primarySoft))
            .replaceAll('#FFFFFE', _hex(context.cs.surfaceContainerLowest))
            .replaceAll('#2B2440', dark ? '#E9E6FF' : '#2B2440')
            // "ink" details (hair, mic stand): lighter in dark mode so they don't vanish
            .replaceAll('#241C38', dark ? '#8E80C8' : '#241C38');
        return SvgPicture.string(svg, height: height, fit: BoxFit.contain,
            excludeFromSemantics: true);
      },
    );
  }
}


/// Selectable card used instead of radio buttons and chips (owner feedback: "radio
/// buttons and badges don't give me the feel"). Selected = tinted, primary border, check.
class SelectTile extends StatelessWidget {
  const SelectTile({super.key, required this.title, required this.selected, required this.onTap,
      this.subtitle, this.icon, this.tags = const [], this.leading, this.dense = false});
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? leading;
  final bool selected, dense;
  final VoidCallback onTap;
  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    final sr = context.sr;
    final cs = context.cs;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: selected ? sr.primarySoft : cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: selected ? cs.primary : sr.outline, width: selected ? 1.6 : 1),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(dense ? 12 : 14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (leading != null) ...[leading!, const SizedBox(width: 12)]
              else if (icon != null) ...[
                Container(
                  width: 38, height: 38,
                  decoration: BoxDecoration(
                    color: selected ? cs.primary : sr.surface2,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 20, color: selected ? cs.onPrimary : sr.muted),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: context.tt.titleSmall),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: context.tt.bodySmall),
                  ],
                  if (tags.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      for (final tag in tags)
                        ScorePill(label: tag, colors: (fg: sr.muted, bg: sr.surface2)),
                    ]),
                  ],
                ]),
              ),
              const SizedBox(width: 8),
              Icon(selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                  color: selected ? cs.primary : sr.outline, size: 22),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Gradient initial avatar for a named interviewer.
class InterviewerAvatar extends StatelessWidget {
  const InterviewerAvatar(this.name, {super.key, this.size = 44});
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size, height: size,
        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: SrColors.ai),
        alignment: Alignment.center,
        child: Text(name.isEmpty ? '?' : name[0],
            style: context.tt.titleLarge?.copyWith(color: Colors.white, fontSize: size * .42)),
      );
}
