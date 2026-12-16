import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:hired/core/theme/app_theme.dart';
import 'package:hired/features/onboarding/onboarding_screen.dart';

void main() {
  for (final (name, size) in [('small phone', Size(360, 640)), ('Pixel 7', Size(412, 915))]) {
    testWidgets('the privacy slide, with the free-tier data note, fits a $name', (tester) async {
      tester.view.devicePixelRatio = 3;
      tester.view.physicalSize = size * 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(theme: buildHiredTheme(Brightness.dark), home: const OnboardingScreen()));
      for (var i = 0; i < 2; i++) {
        await tester.fling(find.byType(PageView), Offset(-size.width, 0), 2000);
        for (var f = 0; f < 20; f++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      expect(find.textContaining('Google may use it to improve its products'), findsOneWidget);
      expect(find.text('Notifications'), findsOneWidget);
      // A RenderFlex overflow is reported as an exception, which fails the test.
      expect(tester.takeException(), isNull);
    });
  }
}
