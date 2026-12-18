import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hired/core/scoring/readiness.dart';
import 'package:hired/core/scoring/readiness_breakdown.dart';
import 'package:hired/core/theme/app_theme.dart';
import 'package:hired/core/widgets/empty_state.dart';
import 'package:hired/features/home/widgets/readiness_breakdown_card.dart';

const _labels = {
  SubScore.resume: 'Resume',
  SubScore.interview: 'Interview',
  SubScore.communication: 'Speaking',
  SubScore.presence: 'Presence',
};

Widget _wrap(Widget child) => MaterialApp(
      theme: buildHiredTheme(Brightness.dark),
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('readinessBreakdown', () {
    test('points add up to the readiness score', () {
      const s = SubScores(resume: 80, interview: 60, communication: 70, presence: 50);
      final parts = readinessBreakdown({for (final k in SubScore.values) k: s[k]});
      expect(parts.fold<double>(0, (a, p) => a + p.points).round(), readinessScore(s));
    });

    test('lift is weighted distance to the ready line', () {
      final parts = readinessBreakdown({SubScore.resume: 80, SubScore.interview: 65, SubScore.communication: null, SubScore.presence: 75});
      expect(parts[0].lift, 0);
      expect(parts[1].lift, closeTo(3.5, 1e-9));
      expect(parts[2].lift, closeTo(15, 1e-9));
      expect(parts[2].measured, isFalse);
      expect(parts[3].lift, 0);
    });

    test('biggest lift prefers the heavier area over the lower number', () {
      // Interview 60 (35%) gains 5.25; Presence 50 (15%) gains 3.75.
      final parts = readinessBreakdown({SubScore.resume: 90, SubScore.interview: 60, SubScore.communication: 80, SubScore.presence: 50});
      expect(biggestLift(parts), SubScore.interview);
    });

    test('no biggest lift once every area is ready', () {
      final parts = readinessBreakdown({for (final k in SubScore.values) k: 75});
      expect(biggestLift(parts), isNull);
    });

    test('weights sum to one', () {
      expect(SubScore.values.fold<double>(0, (a, k) => a + readinessWeight(k)), closeTo(1, 1e-9));
    });
  });

  testWidgets('breakdown card shows every area, marks the biggest lift and opens it', (tester) async {
    SubScore? opened;
    final parts = readinessBreakdown({SubScore.resume: 82, SubScore.interview: 58, SubScore.communication: null, SubScore.presence: 70});
    await tester.pumpWidget(_wrap(ReadinessBreakdownCard(parts: parts, labels: _labels, onOpen: (k) => opened = k)));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel(RegExp(r'^Resume, weight 30 percent, score 82')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Speaking, weight 20 percent, not measured yet')), findsOneWidget);
    // Speaking unmeasured: 75 x 20% = 15 points, more than Interview's 17 x 35% = 5.95.
    expect(find.bySemanticsLabel(RegExp(r'^Speaking.*\+15 pts')), findsOneWidget);

    await tester.tap(find.bySemanticsLabel(RegExp(r'^Interview')));
    expect(opened, SubScore.interview);
  });

  testWidgets('breakdown rows are at least 48dp tall', (tester) async {
    final parts = readinessBreakdown({for (final k in SubScore.values) k: 60});
    await tester.pumpWidget(_wrap(ReadinessBreakdownCard(parts: parts, labels: _labels, onOpen: (_) {})));
    await tester.pumpAndSettle();
    for (final label in _labels.values) {
      expect(tester.getSize(find.bySemanticsLabel(RegExp('^$label'))).height, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('empty state shows its message and runs its one action', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(_wrap(EmptyState(
      icon: Icons.inbox_rounded,
      title: 'Nothing here yet',
      message: 'Add your first one.',
      actionLabel: 'Add one',
      onAction: () => tapped++,
    )));
    expect(find.text('Nothing here yet'), findsOneWidget);
    expect(find.text('Add your first one.'), findsOneWidget);
    await tester.tap(find.text('Add one'));
    expect(tapped, 1);
  });

  testWidgets('empty state without an action shows no button', (tester) async {
    await tester.pumpWidget(_wrap(const EmptyState(icon: Icons.inbox_rounded, title: 'T', message: 'M')));
    expect(find.byType(FilledButton), findsNothing);
  });
}
