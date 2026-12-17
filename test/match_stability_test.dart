import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hired/features/resume/data/jd_requirement_cache.dart';
import 'package:hired/features/resume/domain/match_models.dart';
import 'package:hired/features/resume/domain/match_stability.dart';

void main() {
  group('job description key', () {
    test('the same job pasted with different spacing or case is the same job', () {
      expect(jdKey('Java  developer\n\nKafka, AWS '), jdKey('java developer kafka, aws'));
    });

    test('a different job is a different key', () {
      expect(jdKey('Java developer'), isNot(jdKey('Kotlin developer')));
    });
  });

  group('levels', () {
    test('relevance levels map to fixed values', () {
      expect(relevanceOf('none'), 0);
      expect(relevanceOf('partial'), 0.5);
      expect(relevanceOf('strong'), 1);
    });

    test('an unknown level is a format error, so the call is retried', () {
      expect(() => relevanceOf('somewhat'), throwsFormatException);
    });

    test('a 1 to 5 rubric level becomes 0 to 100', () {
      expect(rubricOf(1), 0);
      expect(rubricOf(3), 50);
      expect(rubricOf(5), 100);
      expect(rubricOf(9), 100);
      expect(rubricOf(0), 0);
    });
  });

  group('grading against a fixed list', () {
    const asked = [
      JdRequirement(skill: 'Java', required: true),
      JdRequirement(skill: 'Apache Kafka', required: false),
    ];

    test('keeps the asked order and the asked required flag, even if the model reorders', () {
      final reqs = gradeAgainst(asked, [
        {'skill': 'apache kafka', 'matched': false, 'level': 'none', 'evidence': null},
        {'skill': 'Java', 'matched': true, 'level': 'strong', 'evidence': 'Built services in Java'},
      ]);
      expect([for (final r in reqs) r.skill], ['Java', 'Apache Kafka']);
      expect(reqs[0].required, isTrue);
      expect(reqs[0].matched, isTrue);
      expect(reqs[0].relevance, 1);
      expect(reqs[0].evidence, 'Built services in Java');
      expect(reqs[1].required, isFalse);
      expect(reqs[1].relevance, 0);
    });

    test('a requirement the model skipped is a format error, so the list can never shrink', () {
      expect(
        () => gradeAgainst(asked, [
          {'skill': 'Java', 'matched': true, 'level': 'strong', 'evidence': 'Java'},
        ]),
        throwsFormatException,
      );
    });

    test('extra items the model invented are ignored', () {
      final reqs = gradeAgainst(asked, [
        {'skill': 'Java', 'matched': true, 'level': 'strong', 'evidence': 'Java'},
        {'skill': 'Apache Kafka', 'matched': false, 'level': 'none', 'evidence': null},
        {'skill': 'Rust', 'matched': true, 'level': 'strong', 'evidence': 'Rust'},
      ]);
      expect(reqs.length, 2);
    });
  });

  group('evidence collapse', () {
    Requirement req(bool matched, String? evidence) =>
        Requirement(skill: 's', required: true, matched: matched, relevance: 1, evidence: evidence);

    test('most claimed matches failing the verbatim check means the answer was malformed', () {
      final claimed = [req(true, 'a'), req(true, 'b'), req(true, 'c'), req(true, 'd')];
      final verified = [req(false, null), req(false, null), req(false, null), req(true, 'd')];
      expect(evidenceCollapsed(claimed, verified), isTrue);
    });

    test('a few unverified lines are normal and kept as they are', () {
      final claimed = [req(true, 'a'), req(true, 'b'), req(true, 'c'), req(true, 'd')];
      final verified = [req(true, 'a'), req(true, 'b'), req(false, null), req(true, 'd')];
      expect(evidenceCollapsed(claimed, verified), isFalse);
    });

    test('a resume that really matches nothing is not a collapse', () {
      final none = [req(false, null), req(false, null), req(false, null)];
      expect(evidenceCollapsed(none, none), isFalse);
    });

    test('one or two claimed matches are too few to call it', () {
      final claimed = [req(true, 'a'), req(true, 'b')];
      final verified = [req(false, null), req(false, null)];
      expect(evidenceCollapsed(claimed, verified), isFalse);
    });
  });

  group('requirement list', () {
    test('round-trips through JSON', () {
      const list = JdRequirements(role: 'SDE 1', items: [JdRequirement(skill: 'Java', required: true)]);
      final back = JdRequirements.fromJson(list.toJson());
      expect(back.role, 'SDE 1');
      expect(back.items.single.skill, 'Java');
      expect(back.items.single.required, isTrue);
    });

    test('duplicate skills are dropped so one skill cannot count twice', () {
      final list = JdRequirements.fromJson({
        'role': 'SDE',
        'items': [
          {'skill': 'Java', 'required': true},
          {'skill': ' java ', 'required': false},
          {'skill': 'SQL', 'required': false},
        ],
      });
      expect([for (final i in list.items) i.skill], ['Java', 'SQL']);
    });
  });

  group('result cache', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('matchcache'));
    tearDown(() => dir.deleteSync(recursive: true));

    const result = MatchResult(
      role: 'SDE 1',
      requirements: [
        Requirement(skill: 'Java', required: true, matched: true, relevance: 1, evidence: 'Built it in Java'),
        Requirement(skill: 'Kafka', required: false, matched: false, relevance: 0.5),
      ],
      rubric: Rubric(relevance: 75, impact: 50, ats: 100),
      sections: [SectionFeedback(section: 'Projects', note: 'Add numbers', evidence: 'Built it in Java')],
      fixes: ['Quantify the seat finder'],
    );

    test('a result survives a round trip with the same scores', () {
      final back = MatchResult.fromJson(result.toJson());
      expect(back.overall, result.overall);
      expect(back.keywordScore, result.keywordScore);
      expect(back.semanticScore, result.semanticScore);
      expect(back.rubricScore, result.rubricScore);
      expect(back.requirements.first.evidence, 'Built it in Java');
      expect(back.requirements.last.evidence, isNull);
      expect(back.sections.single.note, 'Add numbers');
      expect(back.fixes, ['Quantify the seat finder']);
    });

    test('the same resume and job return the same result without asking again', () async {
      final cache = MatchResultCache.file(File('${dir.path}/m.json'));
      var calls = 0;
      Future<MatchResult> score() async {
        calls++;
        return result;
      }

      final a = await cache.get({'name': 'A'}, 'Job', 'model', score);
      final b = await cache.get({'name': 'A'}, 'Job', 'model', score);
      expect(calls, 1);
      expect(b.overall, a.overall);
    });

    test('any edit to the resume is scored afresh', () async {
      final cache = MatchResultCache.file(File('${dir.path}/m.json'));
      var calls = 0;
      Future<MatchResult> score() async {
        calls++;
        return result;
      }

      await cache.get({'name': 'A', 'skills': ['Java']}, 'Job', 'model', score);
      await cache.get({'name': 'A', 'skills': ['Java', 'SQL']}, 'Job', 'model', score);
      expect(calls, 2);
    });

    test('keeps only the newest entries', () async {
      final cache = JsonCache<int>(
        locate: () async => File('${dir.path}/n.json'),
        fromJson: (j) => j['v'] as int,
        toJson: (v) => {'v': v},
        maxEntries: 2,
      );
      await cache.get('a', () async => 1);
      await cache.get('b', () async => 2);
      await cache.get('c', () async => 3);
      var recomputed = false;
      await cache.get('a', () async {
        recomputed = true;
        return 1;
      });
      expect(recomputed, isTrue);
    });
  });

  group('cache', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('jdcache'));
    tearDown(() => dir.deleteSync(recursive: true));

    const list = JdRequirements(role: 'SDE', items: [JdRequirement(skill: 'Java', required: true)]);

    test('reads a job description once, then answers from the cache', () async {
      final cache = JdRequirementCache.file(File('${dir.path}/jd.json'));
      var calls = 0;
      Future<JdRequirements> extract() async {
        calls++;
        return list;
      }

      await cache.get('Java developer', extract);
      await cache.get('java   developer', extract);
      expect(calls, 1);
    });

    test('two matches started together share one read', () async {
      final cache = JdRequirementCache.file(File('${dir.path}/jd.json'));
      var calls = 0;
      Future<JdRequirements> extract() async {
        calls++;
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return list;
      }

      await Future.wait([cache.get('Job', extract), cache.get('Job', extract)]);
      expect(calls, 1);
    });

    test('survives a restart', () async {
      final file = File('${dir.path}/jd.json');
      await JdRequirementCache.file(file).get('Job', () async => list);
      final again = await JdRequirementCache.file(file).get('Job', () async => throw StateError('should be cached'));
      expect(again.items.single.skill, 'Java');
    });

    test('a failed read is not cached, so the next try asks again', () async {
      final cache = JdRequirementCache.file(File('${dir.path}/jd.json'));
      await expectLater(cache.get('Job', () async => throw const FormatException('bad')), throwsFormatException);
      final ok = await cache.get('Job', () async => list);
      expect(ok.role, 'SDE');
    });

    test('a damaged cache file is ignored, not fatal', () async {
      final file = File('${dir.path}/jd.json')..writeAsStringSync('{not json');
      final r = await JdRequirementCache.file(file).get('Job', () async => list);
      expect(r.role, 'SDE');
    });
  });

  group('sentence-like requirements', () {
    JdRequirements reqs(List<String> skills) =>
        JdRequirements(role: 'r', items: [for (final s in skills) JdRequirement(skill: s, required: true)]);

    test('short skill names pass', () {
      expect(sentenceLike(reqs(['Java', 'Spring Boot', 'PostgreSQL', 'Kafka', 'Docker on AWS'])), isFalse);
    });

    test('a list made of JD sentences is rejected', () {
      expect(
        sentenceLike(reqs([
          'Design and build RESTful microservices in Java and Spring Boot',
          'Model data in PostgreSQL and optimise slow queries',
          'Integrate with message queues such as Kafka for event-driven workflows',
          'Kafka',
        ])),
        isTrue,
      );
    });

    test('one longer item among short ones is fine', () {
      expect(sentenceLike(reqs(['Java', 'SQL', 'Git', 'Good communication and a willingness to learn quickly'])), isFalse);
    });
  });

  test('gradeAgainst accepts a skill echoed back with its (required) marker', () {
    final out = gradeAgainst(
      [const JdRequirement(skill: 'Java', required: true)],
      [{'skill': 'Java (required)', 'matched': true, 'level': 'strong', 'evidence': null}],
    );
    expect(out.single.skill, 'Java');
    expect(out.single.required, isTrue);
  });
}
