import 'readiness.dart';

/// How one area feeds the readiness total: what it adds now, and what it would add if brought up to [readyThreshold].
class AreaContribution {
  const AreaContribution({required this.area, required this.score, required this.points, required this.lift});

  final SubScore area;

  /// The latest measured score, or null when the area has not been measured.
  final int? score;

  /// Points this area adds to readiness today (score times weight).
  final double points;

  /// Readiness points gained if this area reached [readyThreshold]; zero when it already has.
  final double lift;

  int get weightPercent => (readinessWeight(area) * 100).round();
  bool get measured => score != null;
}

/// One entry per area, in [SubScore] order. Unmeasured areas add nothing and show their full lift.
List<AreaContribution> readinessBreakdown(Map<SubScore, int?> scores) => [
      for (final k in SubScore.values)
        () {
          final s = scores[k]?.clamp(0, 100);
          final w = readinessWeight(k);
          final now = (s ?? 0) * w;
          final gap = readyThreshold - (s ?? 0);
          return AreaContribution(area: k, score: s, points: now, lift: gap > 0 ? gap * w : 0);
        }(),
    ];

/// The area whose improvement to [readyThreshold] lifts readiness the most; ties keep enum order. Null when every
/// area is ready. Weighting matters: a 60 in Interview (35%) beats a 55 in Presence (15%).
SubScore? biggestLift(List<AreaContribution> parts) {
  AreaContribution? best;
  for (final p in parts) {
    if (p.lift > 0 && (best == null || p.lift > best.lift)) best = p;
  }
  return best?.area;
}
