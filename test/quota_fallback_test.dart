import 'package:flutter_test/flutter_test.dart';
import 'package:hired/core/ai/structured.dart';
import 'package:hired/core/config/ai_config.dart';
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
}
