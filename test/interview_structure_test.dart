import 'package:flutter_test/flutter_test.dart';
import 'package:hired/features/interview/domain/evaluation_models.dart';

QuestionEval _q({required int modelStructure, required List<bool> star}) => QuestionEval(
      question: 'Tell me about a project',
      structure: Dimension(score: modelStructure, evidence: 'I built it'),
      relevance: const Dimension(score: 4),
      depth: const Dimension(score: 3),
      clarity: const Dimension(score: 4),
      situation: star[0],
      task: star[1],
      action: star[2],
      result: star[3],
      good: 'g',
      fix: 'f',
      modelAnswer: 'm',
    );

void main() {
  test('structure is 1 plus the STAR parts covered, whatever the model rated it', () {
    final e = InterviewEvaluation(
      headline: 'h',
      topFixes: const ['a', 'b', 'c'],
      questions: [
        _q(modelStructure: 5, star: [true, false, true, false]),
        _q(modelStructure: 1, star: [true, true, true, true]),
        _q(modelStructure: 4, star: [false, false, false, false]),
      ],
    ).withStarStructure();
    expect([for (final q in e.questions) q.structure.score], [3, 5, 1]);
    expect(e.questions.first.structure.evidence, 'I built it');
    expect(e.questions.first.relevance.score, 4);
  });

  test('the same STAR answers always give the same interview score', () {
    InterviewEvaluation run(int modelStructure) => InterviewEvaluation(
          headline: 'h',
          topFixes: const ['a', 'b', 'c'],
          questions: [_q(modelStructure: modelStructure, star: [true, true, true, false])],
        ).withStarStructure();
    expect(run(2).interviewScore, run(5).interviewScore);
  });
}
