import 'package:flutter/material.dart';

import '../../../core/motion/motion.dart';
import '../../../core/scoring/readiness.dart';
import '../../../core/scoring/readiness_breakdown.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/glass.dart';

/// The four weighted areas behind the readiness number: each row shows the latest score against the ready line, the
/// points it adds today and how many more it would add at 75. The row with the biggest lift is marked, so the
/// "what next" answer is visible, not just asserted.
class ReadinessBreakdownCard extends StatelessWidget {
  const ReadinessBreakdownCard({super.key, required this.parts, required this.labels, required this.onOpen});

  final List<AreaContribution> parts;
  final Map<SubScore, String> labels;
  final ValueChanged<SubScore> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.hc;
    final focus = biggestLift(parts);
    final total = parts.fold<double>(0, (a, p) => a + p.points).round();
    return Glass(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(child: SectionLabel('How your score adds up')),
            Text('$total / 100', style: HiredText.small.copyWith(color: c.text3, fontFeatures: const [FontFeature.tabularFigures()])),
          ]),
          const SizedBox(height: HiredSpace.sm),
          for (final p in parts)
            _AreaRow(part: p, label: labels[p.area]!, focus: p.area == focus, onTap: () => onOpen(p.area)),
        ],
      ),
    );
  }
}

String _pts(double v) => v >= 9.95 ? v.round().toString() : v.toStringAsFixed(1).replaceAll('.0', '');

class _AreaRow extends StatelessWidget {
  const _AreaRow({required this.part, required this.label, required this.focus, required this.onTap});

  final AreaContribution part;
  final String label;
  final bool focus;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.hc;
    final s = part.score;
    final tone = s == null ? c.text3 : c.band(s);
    final liftText = part.lift <= 0 ? 'At the ready line' : '+${_pts(part.lift)} pts if you reach $readyThreshold';
    final semantics = '$label, weight ${part.weightPercent} percent, '
        '${s == null ? 'not measured yet' : 'score $s, adds ${_pts(part.points)} points'}. $liftText.';
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: PressScale(
        scale: 0.985,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            Haptics.tap();
            onTap();
          },
          // 48dp minimum: each row is a full-width touch target.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: HiredSpace.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text(label, style: HiredText.body.copyWith(color: c.text, fontWeight: focus ? FontWeight.w600 : FontWeight.w500)),
                    const SizedBox(width: 6),
                    Text('${part.weightPercent}%', style: HiredText.label.copyWith(color: c.text3)),
                    if (focus) ...[const SizedBox(width: HiredSpace.sm), const Tag('Biggest lift')],
                    const Spacer(),
                    Text(s == null ? '–' : '$s', style: HiredText.num(20).copyWith(color: tone)),
                  ]),
                  const SizedBox(height: 6),
                  _ScoreTrack(value: (s ?? 0) / 100, color: focus ? c.ember : tone),
                  const SizedBox(height: 4),
                  Text(
                    s == null ? 'Not measured · $liftText' : 'Adds ${_pts(part.points)} · $liftText',
                    style: HiredText.tiny.copyWith(color: c.text3),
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

/// A thin bar with a fixed mark at the ready line, so "how far to go" is a distance the eye can read.
class _ScoreTrack extends StatelessWidget {
  const _ScoreTrack({required this.value, required this.color});
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.hc;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: 8,
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        return Stack(children: [
          Positioned.fill(
            top: 2,
            bottom: 2,
            child: DecoratedBox(decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(2))),
          ),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
            duration: reduce ? Duration.zero : HiredMotion.scoreReveal,
            curve: HiredMotion.easeOutQuart,
            builder: (_, v, __) => Positioned(
              left: 0,
              top: 2,
              bottom: 2,
              width: w * v,
              child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
            ),
          ),
          Positioned(
            left: w * readyThreshold / 100 - 1,
            top: 0,
            bottom: 0,
            width: 2,
            child: DecoratedBox(decoration: BoxDecoration(color: c.text2, borderRadius: BorderRadius.circular(1))),
          ),
        ]);
      }),
    );
  }
}
