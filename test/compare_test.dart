import 'package:flutter_test/flutter_test.dart';
import 'package:hired/features/resume/domain/compare_models.dart';
import 'package:hired/features/resume/domain/match_models.dart';

MatchResult result(String role, {required int rub, int hits = 1, int total = 2}) => MatchResult(
      role: role,
      requirements: [
        for (var i = 0; i < total; i++) Requirement(skill: 's$i', required: true, matched: i < hits, relevance: i < hits ? 1 : 0),
      ],
      rubric: Rubric(relevance: rub, impact: rub, ats: rub),
      sections: const [],
      fixes: const [],
    );

CompareEntry done(String jd, MatchResult r) => CompareEntry(jd: jd, status: CompareStatus.done, result: r);

void main() {
  test('finished entries are ranked best match first', () {
    final entries = [
      done('a', result('Low', rub: 40, hits: 0)),
      done('b', result('High', rub: 90, hits: 2)),
      done('c', result('Mid', rub: 70, hits: 1)),
    ];
    expect(rankedIndices(entries), [1, 2, 0]);
    expect(bestIndex(entries), 1);
  });

  test('entries that failed or are still running are left out of the ranking', () {
    final entries = [
      const CompareEntry(jd: 'a', status: CompareStatus.failed, error: 'quota'),
      done('b', result('Only', rub: 60)),
      const CompareEntry(jd: 'c', status: CompareStatus.running),
    ];
    expect(rankedIndices(entries), [1]);
    expect(bestIndex(entries), 1);
  });

  test('equal scores keep the order the jobs were entered in', () {
    final entries = [done('a', result('One', rub: 50)), done('b', result('Two', rub: 50))];
    expect(rankedIndices(entries), [0, 1]);
  });

  test('with nothing finished there is no best match', () {
    expect(bestIndex(const [CompareEntry(jd: 'a')]), isNull);
    expect(rankedIndices(const []), isEmpty);
  });

  test('only jobs with real text are compared, up to three', () {
    expect(usableJds(['  ', 'x' * 50, 'y' * 10, 'z' * 60, 'w' * 70, 'v' * 80]), ['x' * 50, 'z' * 60, 'w' * 70]);
  });

  test('the gap to the best match is described in plain words', () {
    final entries = [done('a', result('Best', rub: 90, hits: 2)), done('b', result('Next', rub: 50, hits: 1))];
    expect(gapNote(entries, 0), 'Best fit');
    expect(gapNote(entries, 1), '${entries[0].result!.overall - entries[1].result!.overall} points behind');
  });
}
