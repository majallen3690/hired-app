import 'package:flutter_test/flutter_test.dart';
import 'package:hired/features/resume/data/resume_pdf.dart';
import 'package:hired/features/resume/domain/resume_export.dart';

Map<String, dynamic> resume() => {
      'name': 'Asha Rao',
      'skills': ['Java', 'SQL'],
      'education': ['B.Tech CSE, VIT, 2026'],
      'certifications': ['AWS Cloud Practitioner'],
      'experience': [
        {
          'company': 'Acme Labs',
          'role': 'Software Intern',
          'bullets': ['Built a billing service in Java', 'Wrote tests']
        }
      ],
      'projects': [
        {
          'name': 'Seat Finder',
          'tech': ['Flutter'],
          'bullets': ['Built a seat finder app']
        }
      ],
    };

void main() {
  test('typographic characters are made safe for the standard pdf fonts', () {
    expect(pdfSafe('Cut cost ₹5L – saved time • “good”'), 'Cut cost Rs. 5L - saved time - "good"');
    expect(pdfSafe('Café 中'), 'Café ');
  });

  test('replacing a bullet changes only that bullet, wherever it is', () {
    final r = replaceBullet(resume(), 'Built a seat finder app', 'Shipped a seat finder app used by [N] students');
    final proj = (r['projects'] as List).first as Map;
    expect(proj['bullets'], ['Shipped a seat finder app used by [N] students']);
    final exp = (r['experience'] as List).first as Map;
    expect(exp['bullets'], ['Built a billing service in Java', 'Wrote tests']);
  });

  test('the original resume is left untouched', () {
    final base = resume();
    replaceBullet(base, 'Wrote tests', 'Wrote 30 unit tests');
    expect(((base['experience'] as List).first as Map)['bullets'], ['Built a billing service in Java', 'Wrote tests']);
  });

  test('a bullet that is not in the resume changes nothing', () {
    final r = replaceBullet(resume(), 'Not there', 'x');
    expect(r, resume());
  });

  test('bracket placeholders are counted so the user is warned before exporting', () {
    final r = replaceBullet(resume(), 'Wrote tests', 'Wrote [N] tests and cut bugs by [X%]');
    expect(placeholderCount(r), 2);
    expect(placeholderCount(resume()), 0);
  });

  test('the pdf is a real pdf with the resume in it', () async {
    final bytes = await buildResumePdf(resume());
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(1500));
  });

  test('a resume with empty sections still produces a pdf', () async {
    final bytes = await buildResumePdf({'name': 'Asha Rao'});
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
