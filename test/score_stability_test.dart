import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hired/core/ai/answer_store.dart';
import 'package:hired/features/resume/domain/match_models.dart';
import 'package:hired/features/resume/domain/match_stability.dart';

void main() {
  group('literal skill matches', () {
    const resume = 'Skills\nJava, SQL, Git, OOP\nBuilt a REST API in Spring Boot';

    test('a skill the resume names counts, with that line as evidence', () {
      expect(literalEvidence('Git', resume), 'Java, SQL, Git, OOP');
      expect(literalEvidence('Object-oriented design', resume), 'Java, SQL, Git, OOP');
      expect(literalEvidence('REST APIs (required)', resume), 'Built a REST API in Spring Boot');
    });

    test('whole words only, and absent skills stay absent', () {
      expect(literalEvidence('Go', 'Used Google Cloud'), isNull);
      expect(literalEvidence('Kubernetes', resume), isNull);
    });

    test('a missed named skill is turned into a match; others are untouched', () {
      final r = MatchResult(
        role: 'SDE',
        requirements: [
          Requirement(skill: 'Git', required: false, matched: false, relevance: 0, evidence: null),
          Requirement(skill: 'Kubernetes', required: true, matched: false, relevance: 0, evidence: null),
        ],
        rubric: const Rubric(relevance: 3, impact: 3, ats: 3),
        sections: const [],
        fixes: const [],
      );
      final out = withLiteralMatches(r, resume).requirements;
      expect(out[0].matched, isTrue);
      expect(out[0].relevance, 0.5);
      expect(out[1].matched, isFalse);
    });
  });

  group('stored answers', () {
    final schema = Schema.object(properties: {'a': Schema.integer()});
    String key(String text) => requestKey(
        model: 'm', system: 's', parts: [TextPart(text)], schema: schema, temperature: 0);

    test('the same request has the same key; any change is a new key', () {
      expect(key('x'), key('x'));
      expect(key('x'), isNot(key('y')));
      expect(
          requestKey(model: 'm2', system: 's', parts: [TextPart('x')], schema: schema, temperature: 0), isNot(key('x')));
    });

    test('answers survive a restart and the oldest is dropped past the limit', () async {
      final dir = await Directory.systemTemp.createTemp('answers');
      final f = File('${dir.path}/a.json');
      final small = AiAnswerStore(locate: () async => f, maxEntries: 2);
      await small.write('k1', '{"a":1}');
      await small.write('k2', '{"a":2}');
      await small.write('k3', '{"a":3}');
      final again = AiAnswerStore.file(f);
      expect(await again.read('k1'), isNull);
      expect(await again.read('k3'), '{"a":3}');
      await dir.delete(recursive: true);
    });
  });
}
