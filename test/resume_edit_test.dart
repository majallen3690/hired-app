import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hired/features/resume/resume_flow.dart';
import 'package:hired/features/resume/domain/resume_edit.dart';

void main() {
  test('blank lines and blank items are dropped, text is trimmed', () {
    final cleaned = cleanResume({
      'name': '  Asha Rao ',
      'skills': ['Java', '  ', ' SQL '],
      'education': ['', 'B.Tech CSE'],
      'certifications': [' '],
      'experience': [
        {
          'company': ' Acme ',
          'role': 'Intern',
          'bullets': ['Built X', ' ', '  Wrote Y ']
        },
        {'company': '', 'role': '', 'bullets': []},
      ],
      'projects': [
        {
          'name': 'Seat Finder',
          'tech': ['Flutter', ' '],
          'bullets': ['Did a thing']
        },
        {'name': ' ', 'tech': [], 'bullets': []},
      ],
    });
    expect(cleaned['name'], 'Asha Rao');
    expect(cleaned['skills'], ['Java', 'SQL']);
    expect(cleaned['education'], ['B.Tech CSE']);
    expect(cleaned['certifications'], isEmpty);
    final exp = cleaned['experience'] as List;
    expect(exp.length, 1);
    expect((exp.single as Map)['company'], 'Acme');
    expect((exp.single as Map)['bullets'], ['Built X', 'Wrote Y']);
    final proj = cleaned['projects'] as List;
    expect(proj.length, 1);
    expect((proj.single as Map)['tech'], ['Flutter']);
  });

  test('a role or project that has bullets but no title is kept, since the text is real', () {
    final cleaned = cleanResume({
      'name': 'A',
      'experience': [
        {
          'company': '',
          'role': '',
          'bullets': ['Did real work']
        }
      ],
    });
    expect((cleaned['experience'] as List).length, 1);
  });

  test('techs typed as one comma separated line become a list', () {
    expect(splitTech('Flutter, Firebase ,, Python '), ['Flutter', 'Firebase', 'Python']);
    expect(splitTech(''), isEmpty);
  });

  test('a resume with missing sections is cleaned without errors', () {
    final cleaned = cleanResume({'name': 'A'});
    expect(cleaned['skills'], isEmpty);
    expect(cleaned['experience'], isEmpty);
    expect(cleaned['projects'], isEmpty);
  });

  test('the name cannot be saved empty', () {
    expect(isSavable(cleanResume({'name': '  '})), isFalse);
    expect(isSavable(cleanResume({'name': 'Asha'})), isTrue);
  });

  test('other keys the parser produced are left alone', () {
    final cleaned = cleanResume({'name': 'A', 'phone': '123'});
    expect(cleaned['phone'], '123');
  });

  test('saving an edit updates the resume the matches and interviews use', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final flow = container.read(resumeFlowProvider.notifier);
    final ok = flow.saveEdited({
      'name': ' Asha Rao ',
      'skills': ['Java', ' '],
      'experience': [
        {'company': 'Acme', 'role': 'Intern', 'bullets': ['Built X', '']}
      ],
    });
    expect(ok, isTrue);
    final saved = container.read(resumeFlowProvider).resume!;
    expect(saved['name'], 'Asha Rao');
    expect(saved['skills'], ['Java']);
    expect(container.read(resumeFlowProvider).bullets, ['Built X']);
  });

  test('an edit with no name is refused and nothing changes', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final flow = container.read(resumeFlowProvider.notifier);
    expect(flow.saveEdited({'name': ' '}), isFalse);
    expect(container.read(resumeFlowProvider).resume, isNull);
  });
}
