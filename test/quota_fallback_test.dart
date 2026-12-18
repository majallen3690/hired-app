import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hired/core/boot.dart';
import 'package:hired/core/ai/structured.dart';
import 'package:hired/core/config/ai_config.dart';
import 'package:hired/features/interview/domain/evaluation_models.dart';
import 'package:hired/features/intro/domain/intro_models.dart';
import 'package:hired/features/presence/domain/presence_models.dart';
import 'package:hired/features/resume/domain/match_models.dart';

const _quota = 'You exceeded your current quota. Quota exceeded for metric: '
    'generate_content_free_tier_requests, limit: 20';

void main() {
  test('a used-up quota on the main model falls back to the fast model', () {
    expect(quotaFallback(AiConfig.textModel, _quota), AiConfig.fastModel);
  });

  test('the fast model has nothing to fall back to', () {
    expect(quotaFallback(AiConfig.fastModel, _quota), isNull);
  });

  test('a busy main model also falls back', () {
    expect(quotaFallback(AiConfig.textModel, 'Server Error [503]: UNAVAILABLE'), AiConfig.fastModel);
    expect(quotaFallback(AiConfig.textModel, 'The model is overloaded.'), AiConfig.fastModel);
  });

  test('connection and setup errors do not fall back', () {
    expect(quotaFallback(AiConfig.textModel, 'Firebase AI Logic API has not been used in project'), isNull);
    expect(quotaFallback(AiConfig.textModel, 'SocketException: Failed host lookup'), isNull);
  });

  test('a match result keeps the model that scored it through save and evidence checks', () {
    const r = MatchResult(
      role: 'SDE',
      requirements: [Requirement(skill: 'Java', required: true, matched: true, relevance: 1, evidence: 'Java')],
      rubric: Rubric(relevance: 50, impact: 50, ats: 50),
      sections: [],
      fixes: [],
      scoredBy: AiConfig.fastModel,
    );
    expect(MatchResult.fromJson(r.toJson()).scoredBy, AiConfig.fastModel);
    expect(r.withVerifiedEvidence('Java').scoredBy, AiConfig.fastModel);
    expect(MatchResult.fromJson({...r.toJson()}..remove('scoredBy')).scoredBy, isNull);
  });

  test('backupModel names only a model other than the usual one', () {
    expect(backupModel(AiConfig.textModel), isNull);
    expect(backupModel(AiConfig.fastModel), AiConfig.fastModel);
  });

  group('interview, intro and presence evaluations keep the backup model', () {
    const dim = Dimension(score: 4, evidence: 'I built a parser');
    const q = QuestionEval(
      question: 'Tell me about a project',
      structure: dim,
      relevance: dim,
      depth: dim,
      clarity: dim,
      situation: true,
      task: true,
      action: true,
      result: false,
      good: 'g',
      fix: 'f',
      modelAnswer: 'm',
    );
    const interview = InterviewEvaluation(headline: 'h', questions: [q], topFixes: ['a']);

    test('interview', () {
      final e = interview.withScoredBy(AiConfig.fastModel);
      expect(InterviewEvaluation.fromJson(e.toJson()).scoredBy, AiConfig.fastModel);
      expect(e.withVerifiedEvidence('I built a parser').scoredBy, AiConfig.fastModel);
      expect(interview.toJson().containsKey('scoredBy'), isFalse);
      expect(InterviewEvaluation.fromJson(interview.toJson()).scoredBy, isNull);
      expect(e.interviewScore, interview.interviewScore);
    });

    test('intro', () {
      const part = PartCheck(covered: true, evidence: 'I built a parser', note: '');
      const intro = IntroEvaluation(
        headline: 'h',
        clarity: dim,
        structure: dim,
        confidence: dim,
        who: part,
        what: part,
        why: part,
        good: 'g',
        fix: 'f',
        stronger: 's',
      );
      final e = intro.withScoredBy(AiConfig.fastModel);
      expect(IntroEvaluation.fromJson(e.toJson()).scoredBy, AiConfig.fastModel);
      expect(e.withVerifiedEvidence('I built a parser').scoredBy, AiConfig.fastModel);
      expect(intro.toJson().containsKey('scoredBy'), isFalse);
      expect(IntroEvaluation.fromJson(intro.toJson()).scoredBy, isNull);
      expect(e.contentScore, intro.contentScore);
    });

    test('presence', () {
      const rated = Rated(rating: 4, observation: 'neat');
      const p = PresenceEvaluation(
        attire: null,
        grooming: rated,
        background: rated,
        expression: rated,
        fixes: [Fix(area: FixArea.background, text: 'clear the shelf')],
      );
      final e = p.withScoredBy(AiConfig.fastModel);
      expect(PresenceEvaluation.fromJson(e.toJson()).scoredBy, AiConfig.fastModel);
      expect(p.toJson().containsKey('scoredBy'), isFalse);
      expect(PresenceEvaluation.fromJson(p.toJson()).scoredBy, isNull);
      expect(e.withScoredBy(null).scoredBy, isNull);
    });
  });

  test('a Firebase start-up failure reaches callers as an AiException, so no screen waits for ever', () async {
    final before = firebaseReady;
    firebaseReady = Future<void>.error(Exception('no network'));
    addTearDown(() => firebaseReady = before);
    await expectLater(
      generateStructured<int>(
        model: AiConfig.textModel,
        system: 's',
        parts: [TextPart('x')],
        schema: Schema.integer(),
        parse: (_) => 1,
      ),
      throwsA(isA<AiException>()),
    );
  });
}
