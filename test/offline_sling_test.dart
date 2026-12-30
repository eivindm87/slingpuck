import 'package:flutter_test/flutter_test.dart';
import 'package:sling_puck/game/sling_board_game.dart';
import 'package:sling_puck/game/sling_board_physics.dart';
import 'package:sling_puck/game/sling_physics.dart';
import 'package:sling_puck/models/puck_state.dart';

void main() {
  test('starts with five pucks on each side', () {
    final state = initialSlingState();
    expect(state.pucks, hasLength(10));
    expect(pucksOnSide(state, Team.teal), 5);
    expect(pucksOnSide(state, Team.coral), 5);
    expect(slingWinner(state), isNull);
  });

  test('divider blocks a puck away from the gate', () {
    final state = MatchState(
      pucks: [
        PuckState(id: 'a', team: Team.coral, seat: 0, x: 90, y: 340, vy: -900),
      ],
    );
    for (var i = 0; i < 10; i++) {
      stepSlingPhysics(state, 1 / 60);
    }
    expect(state.pucks.single.y, greaterThan(slingCenter));
    expect(state.pucks.single.vy, greaterThan(0));
    expect(state.pucks.single.active, isTrue);
  });

  test('impacts are reported without changing collision physics', () {
    final state = MatchState(
      pucks: [
        PuckState(id: 'a', team: Team.coral, seat: 0, x: 120, y: 450, vx: 500),
        PuckState(id: 'b', team: Team.coral, seat: 0, x: 157, y: 450),
      ],
    );
    final baseline = state.copy();
    final impacts = <(double, double, double)>[];
    stepSlingPhysics(
      state,
      1 / 60,
      onImpact: (x, y, speed) => impacts.add((x, y, speed)),
    );
    stepSlingPhysics(baseline, 1 / 60);
    expect(impacts, hasLength(1));
    expect(impacts.single.$3, greaterThan(80));
    expect(state.toJson(), baseline.toJson());
  });

  test('wall impacts are reported when the puck bounces', () {
    final state = MatchState(
      pucks: [
        PuckState(id: 'a', team: Team.teal, seat: 1, x: 30, y: 100, vx: -500),
      ],
    );
    final impacts = <double>[];
    stepSlingPhysics(
      state,
      1 / 60,
      onImpact: (_, _, speed) => impacts.add(speed),
    );
    expect(impacts, hasLength(1));
    expect(state.pucks.single.vx, greaterThan(0));
  });

  test('puck crosses through the gate and stays on the board', () {
    final state = MatchState(
      pucks: [
        PuckState(id: 'a', team: Team.coral, seat: 0, x: 180, y: 340, vy: -900),
      ],
    );
    for (var i = 0; i < 10; i++) {
      stepSlingPhysics(state, 1 / 60);
    }
    expect(state.pucks.single.y, lessThan(slingCenter));
    expect(state.pucks.single.active, isTrue);
  });

  test('winning depends on an empty side, not puck color', () {
    final state = initialSlingState();
    for (final puck in state.pucks) {
      puck.y = 500;
    }
    expect(slingWinner(state), Team.teal);
    state.pucks.first.y = slingCenter;
    expect(slingWinner(state), isNull);
    for (final puck in state.pucks) {
      puck.y = 120;
    }
    expect(slingWinner(state), Team.coral);
  });

  test('pulls launch toward the gate and cancellation never launches', () {
    final game = SlingBoardGame(onChanged: () {});
    final bottom = game.state.pucks.firstWhere((puck) => puck.y > slingCenter);
    final startY = bottom.y;
    game.beginPull(1, bottom.x, bottom.y);
    game.movePull(1, bottom.x, bottom.y - 50);
    game.endPull(1);
    expect(bottom.speed, 0);
    expect(bottom.y, startY - 50);
    bottom.y = startY;

    game.beginPull(2, bottom.x, bottom.y);
    game.movePull(2, bottom.x, bottom.y + 100);
    game.endPull(2, cancel: true);
    expect(bottom.speed, 0);

    game.beginPull(3, bottom.x, bottom.y);
    game.movePull(3, bottom.x, bottom.y + 100);
    game.endPull(3);
    expect(bottom.vy, lessThan(0));
    expect(bottom.y, startY + 100);
  });

  test(
    'a puck released before reaching the band stays where it was placed',
    () {
      final game = SlingBoardGame(onChanged: () {});
      final puck = game.state.pucks.firstWhere((puck) => puck.y > slingCenter);
      final startY = puck.y;
      game.beginPull(1, puck.x, puck.y);
      game.movePull(1, puck.x, puck.y + 30);
      game.endPull(1);
      expect(puck.y, startY + 30);
      expect(puck.speed, 0);
    },
  );

  test('both sides can pull at the same time', () {
    final game = SlingBoardGame(onChanged: () {});
    final top = game.state.pucks.firstWhere((puck) => puck.y < slingCenter);
    final bottom = game.state.pucks.firstWhere((puck) => puck.y > slingCenter);
    game.beginPull(1, top.x, top.y);
    game.beginPull(2, bottom.x, bottom.y);
    game.movePull(1, top.x, top.y - 100);
    game.movePull(2, bottom.x, bottom.y + 100);
    game.endPull(1);
    game.endPull(2);
    expect(top.vy, greaterThan(0));
    expect(bottom.vy, lessThan(0));
  });

  test('shot direction depends on release position, not where the band was entered', () {
    for (final side in Team.values) {
      PuckState releaseFrom(double startX, double releaseX) {
        final startY = side == Team.teal ? 145.0 : fieldHeight - 145;
        final endY = side == Team.teal ? 45.0 : fieldHeight - 45;
        final puck = PuckState(
          id: 'test',
          team: side,
          seat: 0,
          x: startX,
          y: startY,
          radius: 16,
        );
        final game = SlingBoardGame(
          initialState: MatchState(pucks: [puck]),
          onChanged: () {},
        );
        game.beginPull(1, startX, startY);
        game.movePull(1, startX, endY);
        game.movePull(1, releaseX, endY);
        game.endPull(1);
        return puck;
      }

      final fromLeft = releaseFrom(70, fieldWidth / 2);
      final fromRight = releaseFrom(fieldWidth - 70, fieldWidth / 2);
      expect(fromLeft.vx, closeTo(0, 0.00001));
      expect(fromRight.vx, closeTo(0, 0.00001));
      expect(fromLeft.vy, closeTo(fromRight.vy, 0.00001));
      expect(releaseFrom(180, 90).vx, greaterThan(0));
      expect(releaseFrom(180, 270).vx, lessThan(0));
    }
  });

  test('each online player controls their own side from the bottom', () {
    final host = slingBoardPosition(90, 500, rotated: false);
    final guest = slingBoardPosition(90, 500, rotated: true);
    expect(host.x, 90);
    expect(host.y, 500);
    expect(guest.x, fieldWidth - 90);
    expect(guest.y, fieldHeight - 500);
    expect(host.y, greaterThan(slingCenter));
    expect(guest.y, lessThan(slingCenter));
  });

  test('guest pull survives newer snapshots and sends a shot', () {
    final state = initialSlingState();
    String? launchedId;
    double? launchedY;
    final guest = SlingBoardGame(
      onChanged: () {},
      initialState: state.copy(),
      isHost: false,
      localSide: Team.teal,
      onLaunch: (id, _, _, _, dy) {
        launchedId = id;
        launchedY = dy;
      },
    );
    final puck = guest.state.pucks.firstWhere((p) => p.y < slingCenter);
    guest.beginPull(1, puck.x, puck.y);
    guest.movePull(1, puck.x, puck.y - 100);
    final update = state.copy()..version = 1;
    guest.applyNetworkState(update);
    guest.endPull(1);
    expect(launchedId, puck.id);
    expect(launchedY, lessThan(0));
    expect(guest.state.pucks.firstWhere((p) => p.id == puck.id).speed, 0);
  });

  test('host accepts only guest-side shots toward the gate', () {
    final game = SlingBoardGame(onChanged: () {});
    final top = game.state.pucks.firstWhere((p) => p.y < slingCenter);
    final bottom = game.state.pucks.firstWhere((p) => p.y > slingCenter);
    expect(game.applyRemoteLaunch(bottom.id, 0, -40, Team.teal), isFalse);
    expect(game.applyRemoteLaunch(top.id, 0, 40, Team.teal), isFalse);
    expect(game.applyRemoteLaunch(top.id, 0, -40, Team.teal), isTrue);
    expect(top.vy, greaterThan(0));
    expect(bottom.speed, 0);
  });

  test(
    'host applies a guest placement and rejects positions off their side',
    () {
      final game = SlingBoardGame(onChanged: () {});
      final top = game.state.pucks.firstWhere((p) => p.y < slingCenter);
      expect(
        game.applyRemoteLaunch(top.id, 0, 0, Team.teal, x: top.x, y: 120),
        isTrue,
      );
      expect(top.y, 120);
      expect(top.speed, 0);
      expect(
        game.applyRemoteLaunch(top.id, 0, -20, Team.teal, x: top.x, y: 500),
        isFalse,
      );
      expect(top.y, 120);
    },
  );

  test('guest release sends its final position and shot to the host', () {
    final host = SlingBoardGame(onChanged: () {});
    final guest = SlingBoardGame(
      onChanged: () {},
      initialState: host.state.copy(),
      isHost: false,
      localSide: Team.teal,
      onLaunch: (id, x, y, dx, dy) {
        expect(
          host.applyRemoteLaunch(id, dx, dy, Team.teal, x: x, y: y),
          isTrue,
        );
      },
    );
    final puck = guest.state.pucks.firstWhere((p) => p.y < slingCenter);
    guest.beginPull(1, puck.x, puck.y);
    guest.movePull(1, puck.x + 30, puck.y - 100);
    guest.endPull(1);

    final hostPuck = host.state.pucks.firstWhere((p) => p.id == puck.id);
    expect(hostPuck.x, puck.x + 30);
    expect(hostPuck.y, puck.y - 100);
    expect(hostPuck.vx, greaterThan(0));
    expect(hostPuck.vy, greaterThan(0));
  });

  test('stale network snapshots do not replace newer puck positions', () {
    final guest = SlingBoardGame(onChanged: () {}, isHost: false);
    final newer = initialSlingState()..version = 2;
    newer.pucks.first.x = 150;
    guest.applyNetworkState(newer);
    final older = initialSlingState()..version = 1;
    guest.applyNetworkState(older);
    expect(guest.state.version, 2);
    expect(guest.state.pucks.first.x, 150);
  });

  test('guest puck display moves smoothly toward the latest snapshot', () {
    final guest = SlingBoardGame(onChanged: () {}, isHost: false);
    final puckId = guest.state.pucks.first.id;
    final startX = guest.state.pucks.first.x;
    final next = initialSlingState()..version = 1;
    next.pucks.first.x = startX + 80;
    guest.applyNetworkState(next);
    final puck = guest.state.pucks.firstWhere((p) => p.id == puckId);
    expect(guest.puckDisplayPosition(puck).x, startX);
    guest.update(1 / 60);
    expect(guest.puckDisplayPosition(puck).x, greaterThan(startX));
    expect(guest.puckDisplayPosition(puck).x, lessThan(puck.x));
  });
}
