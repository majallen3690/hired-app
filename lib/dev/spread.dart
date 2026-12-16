import 'dart:math' as math;

/// How much a score moves when the same input is scored again. Used by the variance probe.
class Spread {
  Spread._(this.values, this.min, this.max, this.median, this.mean, this.sd);

  factory Spread.of(List<num> values) {
    if (values.isEmpty) throw ArgumentError('no runs to summarise');
    final sorted = [...values]..sort();
    final n = sorted.length;
    final mean = sorted.fold<double>(0, (s, v) => s + v) / n;
    final median = n.isOdd ? sorted[n ~/ 2].toDouble() : (sorted[n ~/ 2 - 1] + sorted[n ~/ 2]) / 2;
    // Sample standard deviation: the runs are a sample of everything the model could have returned.
    final sd = n < 2
        ? null
        : math.sqrt(sorted.fold<double>(0, (s, v) => s + (v - mean) * (v - mean)) / (n - 1));
    return Spread._(List.unmodifiable(values), sorted.first, sorted.last, median, mean, sd);
  }

  final List<num> values;
  final num min;
  final num max;
  final double median;
  final double mean;
  final double? sd;

  int get n => values.length;
  num get range => max - min;

  static double _r(double v) => (v * 10).round() / 10;

  Map<String, dynamic> toJson() => {
        'n': n,
        'values': values,
        'min': min,
        'max': max,
        'range': range,
        'median': _r(median),
        'mean': _r(mean),
        'sd': sd == null ? null : _r(sd!),
      };
}
