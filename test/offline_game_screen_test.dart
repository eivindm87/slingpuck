import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sling_puck/game/sling_board_game.dart';
import 'package:sling_puck/game/sling_physics.dart';
import 'package:sling_puck/ui/demo_screen.dart';

void main() {
  testWidgets('offline board accepts a pull and can restart', (tester) async {
    await tester.pumpWidget(MaterialApp(home: DemoScreen(onExit: () {})));
    await tester.pump();

    expect(find.text('5 PUCKS'), findsNWidgets(2));
    final board = find.byWidgetPredicate((widget) => widget is GameWidget);
    final rect = tester.getRect(board);
    final game = tester.widget<GameWidget>(board).game as SlingBoardGame;
    final puck = game.state.pucks.firstWhere(
      (puck) => puck.x == 180 && puck.y > fieldHeight / 2,
    );
    final start = Offset(
      rect.left + puck.x / fieldWidth * rect.width,
      rect.top + puck.y / fieldHeight * rect.height,
    );
    await tester.dragFrom(start, Offset(0, rect.height * 40 / fieldHeight));
    expect(puck.vy, lessThan(0));

    await tester.tap(find.byTooltip('Restart'));
    await tester.pump();
    expect(find.text('5 PUCKS'), findsNWidgets(2));
    final restarted = tester.widget<GameWidget>(board).game as SlingBoardGame;
    expect(restarted, isNot(same(game)));
    expect(restarted.state.pucks.every((puck) => puck.speed == 0), isTrue);
  });
}
