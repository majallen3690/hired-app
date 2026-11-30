import 'package:flutter_test/flutter_test.dart';
import 'package:hired/features/resume/domain/profile_merge.dart';

Map<String, dynamic> resume() => {
      'name': 'Asha Rao',
      'skills': ['Java', 'SQL'],
      'education': ['B.Tech CSE, VIT, 2026'],
      'certifications': ['AWS Cloud Practitioner'],
      'experience': [
        {
          'company': 'Acme Labs',
          'role': 'Software Intern',
          'bullets': ['Built a billing service in Java']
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

Map<String, dynamic> linkedin() => {
      'name': 'Asha R.',
      'skills': ['sql', ' Docker ', 'Kafka'],
      'education': ['b.tech cse, vit, 2026', 'Class XII, DPS'],
      'certifications': ['AWS Cloud Practitioner', 'Google Data Analytics'],
      'experience': [
        {
          'company': 'ACME Labs',
          'role': 'Software Engineering Intern',
          'bullets': ['Worked on billing']
        },
        {
          'company': 'Zoho',
          'role': 'Intern',
          'bullets': ['Wrote test automation']
        }
      ],
      'projects': [
        {'name': 'seat finder', 'tech': ['Dart'], 'bullets': []},
        {
          'name': 'Hired',
          'tech': ['Flutter'],
          'bullets': ['Placement prep app']
        }
      ],
    };

void main() {
  test('the resume stays the source of truth for the name', () {
    final m = mergeProfiles(resume(), linkedin());
    expect(m.merged['name'], 'Asha Rao');
  });

  test('an empty resume name falls back to the LinkedIn name', () {
    final base = resume()..['name'] = '';
    expect(mergeProfiles(base, linkedin()).merged['name'], 'Asha R.');
  });

  test('skills are unioned without case or spacing duplicates, resume first', () {
    final m = mergeProfiles(resume(), linkedin());
    expect(m.merged['skills'], ['Java', 'SQL', 'Docker', 'Kafka']);
    expect(m.addedSkills, 2);
  });

  test('education and certifications are unioned the same way', () {
    final m = mergeProfiles(resume(), linkedin());
    expect(m.merged['education'], ['B.Tech CSE, VIT, 2026', 'Class XII, DPS']);
    expect(m.merged['certifications'], ['AWS Cloud Practitioner', 'Google Data Analytics']);
  });

  test('a role at a company the resume already has is not repeated, and its bullets are not rewritten', () {
    final m = mergeProfiles(resume(), linkedin());
    final exp = m.merged['experience'] as List;
    expect(exp.length, 2);
    expect((exp.first as Map)['bullets'], ['Built a billing service in Java']);
    expect((exp.last as Map)['company'], 'Zoho');
    expect(m.addedRoles, 1);
  });

  test('projects match on name and only new ones are added', () {
    final m = mergeProfiles(resume(), linkedin());
    final names = [for (final p in m.merged['projects'] as List) (p as Map)['name']];
    expect(names, ['Seat Finder', 'Hired']);
    expect(m.addedProjects, 1);
  });

  test('merging twice changes nothing the second time', () {
    final once = mergeProfiles(resume(), linkedin());
    final twice = mergeProfiles(once.merged, linkedin());
    expect(twice.merged, once.merged);
    expect(twice.isEmpty, isTrue);
  });

  test('the inputs are not modified', () {
    final base = resume();
    mergeProfiles(base, linkedin());
    expect(base['skills'], ['Java', 'SQL']);
  });

  test('missing or null sections in the LinkedIn profile are tolerated', () {
    final m = mergeProfiles(resume(), {'name': 'x', 'skills': null});
    expect(m.merged['skills'], ['Java', 'SQL']);
    expect(m.isEmpty, isTrue);
  });

  test('the summary reads in plain words', () {
    expect(mergeProfiles(resume(), linkedin()).summary, 'Added 2 skills, 1 role, 1 project and 2 other details');
    expect(mergeProfiles(resume(), {'skills': ['Go']}).summary, 'Added 1 skill');
    expect(mergeProfiles(resume(), {}).summary, 'Nothing new beyond your resume');
  });
}
