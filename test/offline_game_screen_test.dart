import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sling_puck/game/sling_board_game.dart';
import 'package:sling_puck/game/sling_board_physics.dart';
import 'package:sling_puck/game/sling_physics.dart';
import 'package:sling_puck/models/puck_state.dart';
import 'package:sling_puck/offline_demo.dart' as offline_demo;
import 'package:sling_puck/ui/auth_screen.dart';
import 'package:sling_puck/ui/demo_screen.dart';
import 'package:sling_puck/ui/match_result_overlay.dart';

Future<List<int>> _boardPixels(SlingBoardGame game) async {
  final recorder = ui.PictureRecorder();
  game.render(Canvas(recorder));
  final picture = recorder.endRecording();
  final image = await picture.toImage(fieldWidth.toInt(), fieldHeight.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final bytes = data!.buffer.asUint8List().toList();
  image.dispose();
  picture.dispose();
  return bytes;
}

void main() {
  testWidgets('standalone demo starts in the local lobby', (tester) async {
    offline_demo.main();
    await tester.pump();

    expect(find.text('LOCAL LOBBY'), findsOneWidget);
    expect(find.byType(GameWidget), findsNothing);
    expect(find.text('BACK'), findsNothing);
    await tester.tap(find.text('PLAY'));
    await tester.pump();
    expect(find.text('SLING PUCK · LOCAL TWO PLAYERS'), findsOneWidget);
    expect(find.text('5 PUCKS'), findsNWidgets(2));
    expect(find.text('userId1 (placeholder)'), findsOneWidget);
    expect(find.text('userId2 (placeholder)'), findsOneWidget);
    expect(find.text('BACKEND SETUP REQUIRED'), findsNothing);
    expect(find.text('SIGN IN'), findsNothing);
  });

  testWidgets('a puck collision draws a visible splash', (tester) async {
    final state = MatchState(
      pucks: [
        PuckState(id: 'a', team: Team.coral, seat: 0, x: 120, y: 450, vx: 500),
        PuckState(id: 'b', team: Team.coral, seat: 0, x: 157, y: 450),
        PuckState(id: 'c', team: Team.teal, seat: 1, x: 180, y: 100),
      ],
    );
    final animated = SlingBoardGame(
      initialState: state.copy(),
      onChanged: () {},
    );
    final plain = SlingBoardGame(initialState: state.copy(), onChanged: () {})
      ..effectsEnabled = false;
    for (final game in [animated, plain]) {
      game.onGameResize(Vector2(fieldWidth, fieldHeight));
      game.update(1 / 60);
    }

    final images = await tester.runAsync(
      () async => [await _boardPixels(animated), await _boardPixels(plain)],
    );
    expect(images, isNotNull);
    expect(images![0], isNot(equals(images[1])));
    expect(animated.state.toJson(), plain.state.toJson());
    animated.winner = Team.teal;
    plain.winner = Team.teal;
    animated.update(1);
    plain.update(1);
    final expired = await tester.runAsync(
      () async => [await _boardPixels(animated), await _boardPixels(plain)],
    );
    expect(expired, isNotNull);
    expect(expired![0], equals(expired[1]));
  });

  testWidgets('pucks change element colour when they cross the board', (
    tester,
  ) async {
    Future<List<int>> pixelsAt(Team team, double y) async {
      final game = SlingBoardGame(
        initialState: MatchState(
          pucks: [PuckState(id: 'a', team: team, seat: 0, x: 180, y: y)],
        ),
        onChanged: () {},
      )..onGameResize(Vector2(fieldWidth, fieldHeight));
      final image = await _boardPixels(game);
      final offset = (y.toInt() * fieldWidth.toInt() + 180) * 4;
      return image.sublist(offset, offset + 4);
    }

    final pixels = await tester.runAsync(
      () async => [
        await pixelsAt(Team.teal, 200),
        await pixelsAt(Team.teal, 400),
        await pixelsAt(Team.coral, 200),
        await pixelsAt(Team.coral, 400),
      ],
    );
    expect(pixels, isNotNull);
    expect(pixels![0], pixels[2]);
    expect(pixels[1], pixels[3]);
    expect(pixels[0], isNot(pixels[1]));
  });

  testWidgets('guest puck colour follows its displayed position', (
    tester,
  ) async {
    final initial = MatchState(
      pucks: [PuckState(id: 'a', team: Team.teal, seat: 1, x: 180, y: 300)],
    );
    final guest = SlingBoardGame(
      initialState: initial.copy(),
      isHost: false,
      onChanged: () {},
    )..onGameResize(Vector2(fieldWidth, fieldHeight));
    final next = initial.copy()..version = 1;
    next.pucks.single.y = 320;
    guest.applyNetworkState(next);

    Future<List<int>> displayedColor() async {
      final y = guest.puckDisplayPosition(guest.state.pucks.single).y.round();
      final image = await _boardPixels(guest);
      final offset = ((y + 5) * fieldWidth.toInt() + 187) * 4;
      return image.sublist(offset, offset + 4);
    }

    final colors = await tester.runAsync(() async {
      final before = await displayedColor();
      guest.update(0.1);
      final after = await displayedColor();
      return [before, after];
    });
    expect(colors![0][2], greaterThan(colors[0][0]));
    expect(colors[1][0], greaterThan(colors[1][2]));
  });

  testWidgets('guests receive each themed impact once from host snapshots', (
    tester,
  ) async {
    final initial = MatchState(
      pucks: [
        PuckState(
          id: 'fire',
          team: Team.coral,
          seat: 0,
          x: 120,
          y: 450,
          vx: 500,
        ),
        PuckState(id: 'ice', team: Team.teal, seat: 1, x: 157, y: 450),
      ],
    );
    final host = SlingBoardGame(initialState: initial.copy(), onChanged: () {})
      ..effectsEnabled = false;
    final guest = SlingBoardGame(
      initialState: initial.copy(),
      isHost: false,
      onChanged: () {},
    );
    final plain = SlingBoardGame(
      initialState: initial.copy(),
      isHost: false,
      onChanged: () {},
    )..effectsEnabled = false;
    for (final game in [host, guest, plain]) {
      game.onGameResize(Vector2(fieldWidth, fieldHeight));
    }
    host.update(1 / 60);
    final snapshot = MatchState.fromJson(host.state.toJson());
    expect(snapshot.impacts.single.elements, {Team.coral});
    guest.applyNetworkState(snapshot);
    plain.applyNetworkState(snapshot);
    final shown = await tester.runAsync(
      () async => [await _boardPixels(guest), await _boardPixels(plain)],
    );
    expect(shown![0], isNot(shown[1]));

    guest.update(1);
    plain.update(1);
    final repeated = snapshot.copy()..version = snapshot.version + 1;
    guest.applyNetworkState(repeated);
    plain.applyNetworkState(repeated);
    final expired = await tester.runAsync(
      () async => [await _boardPixels(guest), await _boardPixels(plain)],
    );
    expect(expired![0], expired[1]);
  });

  testWidgets('fire and frost collisions render distinct coloured effects', (
    tester,
  ) async {
    Future<int> changedPixels(Team element) async {
      final initial = MatchState(pucks: []);
      final animated = SlingBoardGame(
        initialState: initial.copy(),
        isHost: false,
        onChanged: () {},
      );
      final plain = SlingBoardGame(
        initialState: initial.copy(),
        isHost: false,
        onChanged: () {},
      )..effectsEnabled = false;
      final next = initial.copy()..version = 1;
      next.impacts.add(
        MatchImpact(
          version: 0,
          index: 0,
          x: 180,
          y: 400,
          speed: 500,
          elements: {element},
        ),
      );
      for (final game in [animated, plain]) {
        game.onGameResize(Vector2(fieldWidth, fieldHeight));
        game.applyNetworkState(next);
        game.update(0.2);
      }
      final picture = await _boardPixels(animated);
      final background = await _boardPixels(plain);
      var count = 0;
      for (var y = 365; y <= 435; y++) {
        for (var x = 145; x <= 215; x++) {
          final offset = (y * fieldWidth.toInt() + x) * 4;
          final changed =
              picture[offset] != background[offset] ||
              picture[offset + 1] != background[offset + 1] ||
              picture[offset + 2] != background[offset + 2];
          final red = picture[offset];
          final blue = picture[offset + 2];
          if (changed && (element == Team.coral ? red > blue : blue > red)) {
            count++;
          }
        }
      }
      return count;
    }

    final counts = await tester.runAsync(
      () async => [
        await changedPixels(Team.coral),
        await changedPixels(Team.teal),
      ],
    );
    expect(counts![0], greaterThan(20));
    expect(counts[1], greaterThan(20));
  });

  testWidgets('the band stays straight until the puck pulls it back', (
    tester,
  ) async {
    final state = MatchState(
      pucks: [
        PuckState(
          id: 'a',
          team: Team.coral,
          seat: 0,
          x: 180,
          y: 400,
          radius: 16,
        ),
      ],
    );
    final game = SlingBoardGame(initialState: state, onChanged: () {});
    game.onGameResize(Vector2(fieldWidth, fieldHeight));
    final baseline = await tester.runAsync(() => _boardPixels(game));
    game.beginPull(1, 180, 400);
    game.movePull(1, 180, 430);
    final beforeContact = await tester.runAsync(() => _boardPixels(game));

    List<int> pixel(List<int> image, int x, int y) {
      final start = (y * fieldWidth.toInt() + x) * 4;
      return image.sublist(start, start + 4);
    }

    expect(pixel(beforeContact!, 180, 548), pixel(baseline!, 180, 548));
    expect(pixel(beforeContact, 180, 430), isNot(pixel(baseline, 180, 430)));

    game.movePull(1, 180, 570);
    final stretched = await tester.runAsync(() => _boardPixels(game));
    expect(pixel(stretched!, 180, 548), isNot(pixel(baseline, 180, 548)));
    expect(pixel(stretched, 104, 567), isNot(pixel(baseline, 104, 567)));
  });

  testWidgets('a guest sees splashes inferred from a collision snapshot', (
    tester,
  ) async {
    final state = initialSlingState();
    state.pucks.first.vx = 400;
    final animated = SlingBoardGame(
      initialState: state.copy(),
      isHost: false,
      onChanged: () {},
    );
    final plain = SlingBoardGame(
      initialState: state.copy(),
      isHost: false,
      onChanged: () {},
    )..effectsEnabled = false;
    final next = state.copy()..version = 1;
    next.pucks.first.vx = -400;
    for (final game in [animated, plain]) {
      game.onGameResize(Vector2(fieldWidth, fieldHeight));
      game.applyNetworkState(next);
    }
    final images = await tester.runAsync(
      () async => [await _boardPixels(animated), await _boardPixels(plain)],
    );
    expect(images, isNotNull);
    expect(images![0], isNot(equals(images[1])));
    expect(animated.state.toJson(), plain.state.toJson());
  });

  testWidgets('offline board accepts a pull and can restart', (tester) async {
    await tester.pumpWidget(MaterialApp(home: DemoScreen(onExit: () {})));
    await tester.pump();
    await tester.tap(find.text('PLAY'));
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
    await tester.dragFrom(start, Offset(0, rect.height * 100 / fieldHeight));
    expect(puck.vy, lessThan(0));

    await tester.tap(find.byTooltip('Restart'));
    await tester.pump();
    expect(find.text('5 PUCKS'), findsNWidgets(2));
    final restarted = tester.widget<GameWidget>(board).game as SlingBoardGame;
    expect(restarted, isNot(same(game)));
    expect(restarted.state.pucks.every((puck) => puck.speed == 0), isTrue);
  });

  testWidgets('modes are chosen in the lobby and locked during a match', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: DemoScreen(onExit: () {})));
    await tester.pump();
    final board = find.byWidgetPredicate((widget) => widget is GameWidget);
    expect(board, findsNothing);

    await tester.tap(find.text('TURN BASED'));
    await tester.pump();
    await tester.tap(find.text('PLAY'));
    await tester.pump();
    final turnGame = tester.widget<GameWidget>(board).game as SlingBoardGame;
    expect(turnGame.mode, SlingPlayMode.turnBased);
    expect(find.byType(SegmentedButton<SlingPlayMode>), findsNothing);
    expect(find.text('FIRE AT WILL'), findsNothing);
    expect(turnGame.currentTurn, isIn(Team.values));
    expect(
      find.text(
        turnGame.currentTurn == Team.coral ? "FIRE'S TURN" : "ICE'S TURN",
      ),
      findsOneWidget,
    );
    final puck = turnGame.state.pucks.firstWhere(
      (puck) => slingSideAt(puck.y) == turnGame.currentTurn,
    );
    final direction = turnGame.currentTurn == Team.coral ? 1 : -1;
    turnGame.beginPull(1, puck.x, puck.y);
    turnGame.movePull(1, puck.x, puck.y + direction * 100);
    turnGame.endPull(1);
    await tester.pump();
    expect(find.text('WAIT FOR PUCKS TO STOP'), findsOneWidget);

    await tester.tap(find.byTooltip('Restart'));
    await tester.pump();
    final restarted = tester.widget<GameWidget>(board).game as SlingBoardGame;
    expect(restarted, isNot(same(turnGame)));
    expect(restarted.mode, SlingPlayMode.turnBased);

    await tester.tap(find.text('LOBBY'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('CANCEL'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<GameWidget>(board).game, same(restarted));

    await tester.tap(find.text('LOBBY'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('LEAVE MATCH'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(board, findsNothing);
    expect(find.text('LOCAL LOBBY'), findsOneWidget);
    await tester.tap(find.text('FIRE AT WILL'));
    await tester.pump();
    await tester.tap(find.text('PLAY'));
    await tester.pump();
    final simultaneous =
        tester.widget<GameWidget>(board).game as SlingBoardGame;
    expect(simultaneous.mode, SlingPlayMode.fireAtWill);
    expect(simultaneous.currentTurn, isNull);
  });

  testWidgets('mode controls fit a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: DemoScreen()));
    await tester.pump();
    await tester.tap(find.text('TURN BASED'));
    await tester.pump();
    expect(find.text('TURN BASED'), findsOneWidget);
    await tester.tap(find.text('PLAY'));
    await tester.pump();
    expect(find.text('LOBBY'), findsOneWidget);
  });

  testWidgets('fireworks draw and finish without blocking the button', (
    tester,
  ) async {
    var pressed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: MatchResultOverlay(
          title: 'YOU WIN!',
          buttonLabel: 'CONTINUE',
          onPressed: () => pressed = true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));
    final fireworks = find.byKey(const ValueKey('win-fireworks'));
    Future<int> paintedPixels() async {
      final painter = tester.widget<CustomPaint>(fireworks).painter!;
      final recorder = ui.PictureRecorder();
      painter.paint(Canvas(recorder), const Size(300, 500));
      final picture = recorder.endRecording();
      final image = await picture.toImage(300, 500);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final pixels = bytes!.buffer.asUint8List();
      var painted = 0;
      for (var i = 3; i < pixels.length; i += 4) {
        if (pixels[i] != 0) painted++;
      }
      image.dispose();
      picture.dispose();
      return painted;
    }

    final during = await tester.runAsync(paintedPixels);
    expect(during, greaterThan(0));
    await tester.pump(const Duration(seconds: 4));
    final after = await tester.runAsync(paintedPixels);
    expect(after, 0);
    await tester.tap(find.text('CONTINUE'));
    expect(pressed, isTrue);
  });

  testWidgets('offline demo is available from the sign-in screen', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AuthScreen()));
    await tester.tap(find.text('Play offline'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('LOCAL LOBBY'), findsOneWidget);
    await tester.tap(find.text('BACK'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('SIGN IN'), findsOneWidget);
  });

  testWidgets('winning celebrates and play again resets the board', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: DemoScreen(onExit: () {})));
    await tester.pump();
    await tester.tap(find.text('PLAY'));
    await tester.pump();
    final board = find.byWidgetPredicate((widget) => widget is GameWidget);
    final game = tester.widget<GameWidget>(board).game as SlingBoardGame;
    for (final puck in game.state.pucks) {
      puck.y = 100;
    }
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('FIRE WINS!'), findsOneWidget);
    expect(find.byKey(const ValueKey('win-fireworks')), findsOneWidget);
    await tester.tap(find.text('PLAY AGAIN'));
    await tester.pump();
    expect(find.text('5 PUCKS'), findsNWidgets(2));
    expect(find.byKey(const ValueKey('win-fireworks')), findsNothing);
  });

  testWidgets('reduced motion keeps the result usable without fireworks', (
    tester,
  ) async {
    var pressed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MatchResultOverlay(
            title: 'YOU WIN!',
            buttonLabel: 'CONTINUE',
            onPressed: () => pressed = true,
          ),
        ),
      ),
    );
    expect(find.text('YOU WIN!'), findsOneWidget);
    expect(find.byKey(const ValueKey('win-fireworks')), findsNothing);
    await tester.tap(find.text('CONTINUE'));
    expect(pressed, isTrue);
  });
}
