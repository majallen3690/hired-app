import 'package:flutter_test/flutter_test.dart';
import 'package:hired/dev/spread.dart';

void main() {
  test('summarises repeated scores', () {
    final s = Spread.of([79, 67, 59]);
    expect(s.n, 3);
    expect(s.min, 59);
    expect(s.max, 79);
    expect(s.range, 20);
    expect(s.median, 67);
    expect(s.mean, closeTo(68.33, 0.01));
    // Sample standard deviation: the runs are a sample of what the model could return.
    expect(s.sd, closeTo(10.07, 0.01));
  });

  test('an even count takes the middle two for the median', () {
    expect(Spread.of([1, 2, 3, 4]).median, 2.5);
  });

  test('identical runs have no spread', () {
    final s = Spread.of([70, 70, 70]);
    expect(s.range, 0);
    expect(s.sd, 0);
  });

  test('one run has a mean but no standard deviation', () {
    final s = Spread.of([42]);
    expect(s.mean, 42);
    expect(s.sd, isNull);
  });

  test('no runs is an error, not a zero', () {
    expect(() => Spread.of([]), throwsArgumentError);
  });

  test('reports to JSON with rounded numbers', () {
    expect(Spread.of([79, 67, 59]).toJson(), {
      'n': 3,
      'values': [79, 67, 59],
      'min': 59,
      'max': 79,
      'range': 20,
      'median': 67.0,
      'mean': 68.3,
      'sd': 10.1,
    });
  });
}
