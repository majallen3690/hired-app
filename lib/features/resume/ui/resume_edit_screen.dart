import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/motion/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/glass.dart';
import '../resume_flow.dart';

/// One role or project being edited: a title, a detail line and its bullets.
class _Entry {
  _Entry({String title = '', String detail = '', List<String> bullets = const []})
      : title = TextEditingController(text: title),
        detail = TextEditingController(text: detail),
        bullets = [for (final b in bullets) TextEditingController(text: b)];
  final TextEditingController title;
  final TextEditingController detail;
  final List<TextEditingController> bullets;

  void dispose() {
    title.dispose();
    detail.dispose();
    for (final b in bullets) {
      b.dispose();
    }
  }
}

/// Shows the resume as it was read, so a misread line can be fixed before it feeds a match or an interview.
class ResumeEditScreen extends ConsumerStatefulWidget {
  const ResumeEditScreen({super.key});

  @override
  ConsumerState<ResumeEditScreen> createState() => _State();
}

class _State extends ConsumerState<ResumeEditScreen> {
  late final Map<String, dynamic> _original;
  final _name = TextEditingController();
  final _skills = <String>[];
  final _newSkill = TextEditingController();
  final _education = <TextEditingController>[];
  final _certs = <TextEditingController>[];
  final _experience = <_Entry>[];
  final _projects = <_Entry>[];

  @override
  void initState() {
    super.initState();
    _original = ref.read(resumeFlowProvider).resume ?? {'name': ''};
    List<String> strs(Object? v) => [for (final s in (v as List? ?? const [])) '$s'];
    _name.text = '${_original['name'] ?? ''}';
    _skills.addAll(strs(_original['skills']));
    _education.addAll(strs(_original['education']).map((e) => TextEditingController(text: e)));
    _certs.addAll(strs(_original['certifications']).map((e) => TextEditingController(text: e)));
    for (final e in (_original['experience'] as List? ?? const [])) {
      final m = e as Map;
      _experience.add(_Entry(title: '${m['company'] ?? ''}', detail: '${m['role'] ?? ''}', bullets: strs(m['bullets'])));
    }
    for (final p in (_original['projects'] as List? ?? const [])) {
      final m = p as Map;
      _projects.add(_Entry(title: '${m['name'] ?? ''}', detail: strs(m['tech']).join(', '), bullets: strs(m['bullets'])));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _newSkill.dispose();
    for (final c in [..._education, ..._certs]) {
      c.dispose();
    }
    for (final e in [..._experience, ..._projects]) {
      e.dispose();
    }
    super.dispose();
  }

  void _save() {
    final edited = {
      ..._original,
      'name': _name.text,
      'skills': _skills,
      'education': [for (final c in _education) c.text],
      'certifications': [for (final c in _certs) c.text],
      'experience': [
        for (final e in _experience) {'company': e.title.text, 'role': e.detail.text, 'bullets': [for (final b in e.bullets) b.text]},
      ],
      'projects': [
        for (final e in _projects) {'name': e.title.text, 'tech': e.detail.text, 'bullets': [for (final b in e.bullets) b.text]},
      ],
    };
    if (ref.read(resumeFlowProvider.notifier).saveEdited(edited)) {
      context.pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your resume needs a name.')));
    }
  }

  InputDecoration _dec(HiredPalette c, String hint) => InputDecoration(
        hintText: hint,
        hintStyle: HiredText.body.copyWith(color: c.text3),
        filled: true,
        fillColor: c.glassBottom,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: HiredSpace.md, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(HiredRadii.button), borderSide: BorderSide(color: c.hair)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(HiredRadii.button), borderSide: BorderSide(color: c.hair)),
        focusedBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(HiredRadii.button), borderSide: BorderSide(color: c.ember, width: 1.5)),
      );

  Widget _field(HiredPalette c, TextEditingController ctl, String hint, {int lines = 1}) => TextField(
        controller: ctl,
        minLines: 1,
        maxLines: lines,
        style: HiredText.body.copyWith(color: c.text),
        decoration: _dec(c, hint),
      );

  Widget _lineList(HiredPalette c, List<TextEditingController> list, String hint, String addLabel) => Column(children: [
        for (var i = 0; i < list.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: HiredSpace.sm),
            child: Row(children: [
              Expanded(child: _field(c, list[i], hint, lines: 3)),
              IconButton(
                onPressed: () => setState(() => list.removeAt(i).dispose()),
                icon: Icon(Icons.close_rounded, color: c.text3, size: 20),
                tooltip: 'Remove',
              ),
            ]),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextAction(label: addLabel, onPressed: () => setState(() => list.add(TextEditingController()))),
        ),
      ]);

  Widget _entries(HiredPalette c, List<_Entry> list, String titleHint, String detailHint, String addLabel) => Column(children: [
        for (var i = 0; i < list.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: HiredSpace.md),
            child: Glass(
              padding: const EdgeInsets.all(HiredSpace.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: _field(c, list[i].title, titleHint)),
                  IconButton(
                    onPressed: () => setState(() => list.removeAt(i).dispose()),
                    icon: Icon(Icons.delete_outline_rounded, color: c.text3, size: 20),
                    tooltip: 'Remove',
                  ),
                ]),
                const SizedBox(height: HiredSpace.sm),
                _field(c, list[i].detail, detailHint),
                const SizedBox(height: HiredSpace.sm),
                for (var b = 0; b < list[i].bullets.length; b++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: HiredSpace.sm),
                    child: Row(children: [
                      Expanded(child: _field(c, list[i].bullets[b], 'Bullet', lines: 6)),
                      IconButton(
                        onPressed: () => setState(() => list[i].bullets.removeAt(b).dispose()),
                        icon: Icon(Icons.close_rounded, color: c.text3, size: 20),
                        tooltip: 'Remove bullet',
                      ),
                    ]),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextAction(label: 'Add a bullet', onPressed: () => setState(() => list[i].bullets.add(TextEditingController()))),
                ),
              ]),
            ),
          ),
        Align(alignment: Alignment.centerLeft, child: TextAction(label: addLabel, onPressed: () => setState(() => list.add(_Entry())))),
      ]);

  @override
  Widget build(BuildContext context) {
    final c = context.hc;
    return SafeArea(
      child: RevealListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(HiredSpace.screen, HiredSpace.md, HiredSpace.screen, 120),
        children: [
          Row(children: [IconButton(onPressed: () => context.pop(), tooltip: 'Back', icon: Icon(Icons.arrow_back_rounded, color: c.text))]),
          Text.rich(TextSpan(style: HiredText.h1.copyWith(color: c.text), children: [
            const TextSpan(text: 'What we '),
            TextSpan(text: 'read', style: HiredText.h1Em),
            const TextSpan(text: ' from your resume'),
          ])),
          const SizedBox(height: HiredSpace.xs),
          Text('Fix anything we got wrong. Your matches and the interviewer use exactly this.',
              style: HiredText.body.copyWith(color: c.text2)),
          const SizedBox(height: HiredSpace.xl),
          const SectionLabel('Name'),
          const SizedBox(height: HiredSpace.sm),
          _field(c, _name, 'Your name'),
          const SizedBox(height: HiredSpace.xl),
          const SectionLabel('Skills'),
          const SizedBox(height: HiredSpace.sm),
          Wrap(spacing: HiredSpace.sm, runSpacing: HiredSpace.sm, children: [
            for (var i = 0; i < _skills.length; i++)
              InputChip(
                label: Text(_skills[i]),
                onDeleted: () => setState(() => _skills.removeAt(i)),
                backgroundColor: c.glassBottom,
                side: BorderSide(color: c.hair),
                labelStyle: HiredText.small.copyWith(color: c.text),
              ),
          ]),
          const SizedBox(height: HiredSpace.sm),
          Row(children: [
            Expanded(child: _field(c, _newSkill, 'Add a skill')),
            const SizedBox(width: HiredSpace.sm),
            IconButton.filled(
              onPressed: () {
                final t = _newSkill.text.trim();
                if (t.isEmpty) return;
                setState(() => _skills.add(t));
                _newSkill.clear();
              },
              icon: const Icon(Icons.add_rounded),
              tooltip: 'Add skill',
            ),
          ]),
          const SizedBox(height: HiredSpace.xl),
          const SectionLabel('Experience'),
          const SizedBox(height: HiredSpace.sm),
          _entries(c, _experience, 'Company', 'Role', 'Add a role'),
          const SizedBox(height: HiredSpace.lg),
          const SectionLabel('Projects'),
          const SizedBox(height: HiredSpace.sm),
          _entries(c, _projects, 'Project name', 'Technologies, separated by commas', 'Add a project'),
          const SizedBox(height: HiredSpace.lg),
          const SectionLabel('Education'),
          const SizedBox(height: HiredSpace.sm),
          _lineList(c, _education, 'Degree, college, year', 'Add a line'),
          const SizedBox(height: HiredSpace.lg),
          const SectionLabel('Certifications'),
          const SizedBox(height: HiredSpace.sm),
          _lineList(c, _certs, 'Certification', 'Add a certification'),
          const SizedBox(height: HiredSpace.xxl),
          PrimaryButton(label: 'Save changes', icon: Icons.check_rounded, onPressed: _save),
        ],
      ),
    );
  }
}
