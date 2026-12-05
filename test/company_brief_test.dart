import 'package:flutter_test/flutter_test.dart';
import 'package:hired/features/interview/domain/company_brief.dart';

const src = [BriefSource(title: 'Razorpay careers', uri: 'https://razorpay.com/jobs')];

void main() {
  const raw = '''
WHAT THEY DO: Razorpay builds payment gateway and banking software for Indian businesses.
INTERVIEW STYLE: Coding round, then system design on payments, then a values round.
RECENT: Launched a new checkout product this year.
''';

  test('the three labelled lines are read into the brief', () {
    final b = parseBrief('Razorpay', raw, src)!;
    expect(b.company, 'Razorpay');
    expect(b.summary, startsWith('Razorpay builds payment'));
    expect(b.interviewStyle, startsWith('Coding round'));
    expect(b.recent, 'Launched a new checkout product this year.');
    expect(b.grounded, isTrue);
  });

  test('news is dropped when the search returned no sources, so nothing unsourced is shown as recent', () {
    final b = parseBrief('Razorpay', raw, const [])!;
    expect(b.recent, isNull);
    expect(b.grounded, isFalse);
    expect(b.summary, isNotEmpty);
  });

  test('a reply without the what-they-do line is rejected rather than guessed at', () {
    expect(parseBrief('Razorpay', 'I could not find anything.', src), isNull);
  });

  test('labels are matched without caring about case or markdown bold', () {
    final b = parseBrief('Zoho', '**What they do:** Makes business software.\n**Interview style:** Aptitude then technical.', src)!;
    expect(b.summary, 'Makes business software.');
    expect(b.interviewStyle, 'Aptitude then technical.');
  });

  test('the prompt text carries only what the brief holds', () {
    final b = parseBrief('Razorpay', raw, src)!;
    expect(b.promptText, contains('builds payment gateway'));
    expect(b.promptText, contains('values round'));
    final ungrounded = parseBrief('Razorpay', raw, const [])!;
    expect(ungrounded.promptText, isNot(contains('checkout')));
  });

  test('it survives a round trip through json', () {
    final b = parseBrief('Razorpay', raw, src)!;
    final again = CompanyBrief.fromJson(b.toJson());
    expect(again.summary, b.summary);
    expect(again.sources.single.uri, 'https://razorpay.com/jobs');
  });
}
