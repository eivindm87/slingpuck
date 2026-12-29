import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sling_puck/models/achievement.dart';
import 'package:sling_puck/ui/achievement_widget.dart';

void main() {
  testWidgets('locked achievements are dimmed', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AchievementBadge(
          achievement: Achievement.firstWin,
          unlocked: false,
        ),
      ),
    );

    final opacity = tester.widget<Opacity>(
      find.descendant(
        of: find.byType(AchievementBadge),
        matching: find.byType(Opacity),
      ).first,
    );
    expect(opacity.opacity, 0.3);
  });
}
