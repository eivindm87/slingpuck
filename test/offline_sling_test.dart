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
      onImpact: (x, y, speed, _) => impacts.add((x, y, speed)),
    );
    stepSlingPhysics(baseline, 1 / 60);
    expect(impacts, hasLength(1));
    expect(impacts.single.$3, greaterThan(80));
    expect(state.toJson(), baseline.toJson());
  });

  test(
    'collision effects follow the striking puck, including head-on hits',
    () {
      Set<Team> impact(Team left, Team right, double leftVx, double rightVx) {
        final pucks = [
          PuckState(id: 'a', team: left, seat: 0, x: 120, y: 450, vx: leftVx),
          PuckState(id: 'b', team: right, seat: 1, x: 150, y: 450, vx: rightVx),
        ];
        Set<Team>? result;
        resolvePuckCollisions(
          pucks,
          onImpact: (_, _, _, elements) => result = elements,
        );
        return result!;
      }

      expect(impact(Team.coral, Team.teal, 500, 0), {Team.coral});
      expect(impact(Team.coral, Team.teal, 0, -500), {Team.teal});
      expect(impact(Team.teal, Team.teal, 10, 0), {Team.teal});
      expect(impact(Team.coral, Team.coral, 10, 0), {Team.coral});
      expect(impact(Team.coral, Team.teal, 500, -500), {Team.coral, Team.teal});
    },
  );

  test('collision effects follow the puck side after it crosses', () {
    for (final side in Team.values) {
      final y = side == Team.teal ? 200.0 : 450.0;
      final originalTeam = side == Team.teal ? Team.coral : Team.teal;
      final state = MatchState(
        pucks: [
          PuckState(
            id: 'striker',
            team: originalTeam,
            seat: 0,
            x: 120,
            y: y,
            vx: 500,
          ),
          PuckState(id: 'target', team: side, seat: 1, x: 157, y: y),
        ],
      );
      Set<Team>? elements;
      stepSlingPhysics(
        state,
        1 / 60,
        onImpact: (_, _, _, impactElements) => elements = impactElements,
      );
      expect(elements, {side});
    }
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
      onImpact: (_, _, speed, _) => impacts.add(speed),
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

  test('turn-based play switches only after a shot and all pucks stop', () {
    for (final first in Team.values) {
      final game = SlingBoardGame(
        mode: SlingPlayMode.turnBased,
        startingSide: first,
        onChanged: () {},
      );
      final own = game.state.pucks.firstWhere(
        (puck) => slingSideAt(puck.y) == first,
      );
      final opponent = game.state.pucks.firstWhere(
        (puck) => slingSideAt(puck.y) != first,
      );
      final direction = first == Team.teal ? -1 : 1;
      final originalY = own.y;

      game.beginPull(1, opponent.x, opponent.y);
      game.movePull(1, opponent.x, opponent.y - direction * 100);
      game.endPull(1);
      expect(opponent.speed, 0);

      game.beginPull(2, own.x, own.y);
      game.movePull(2, own.x, own.y + direction * 20);
      game.endPull(2);
      expect(own.y, originalY + direction * 20);
      expect(game.currentTurn, first);
      expect(game.waitingForPucks, isFalse);

      game.beginPull(3, own.x, own.y);
      game.movePull(3, own.x, own.y + direction * 100);
      game.endPull(3, cancel: true);
      expect(game.currentTurn, first);
      expect(own.speed, 0);

      game.beginPull(4, own.x, own.y);
      game.movePull(4, own.x, own.y + direction * 100);
      game.endPull(4);
      expect(own.speed, greaterThan(0));
      expect(game.waitingForPucks, isTrue);
      game.beginPull(5, opponent.x, opponent.y);
      game.movePull(5, opponent.x, opponent.y - direction * 100);
      game.endPull(5);
      expect(opponent.speed, 0);

      own.vx = 0;
      own.vy = 0;
      opponent.vx = 10;
      game.update(1 / 60);
      expect(game.currentTurn, first);
      expect(game.waitingForPucks, isTrue);
      opponent.vx = 0;
      opponent.vy = 0;
      game.update(1 / 60);
      expect(game.currentTurn, isNot(first));
      expect(game.waitingForPucks, isFalse);

      game.beginPull(6, opponent.x, opponent.y);
      game.movePull(6, opponent.x, opponent.y - direction * 100);
      game.endPull(6);
      expect(opponent.speed, greaterThan(0));
      expect(game.waitingForPucks, isTrue);
    }
  });

  test('turn-based play cannot start two pulls at once', () {
    final game = SlingBoardGame(
      mode: SlingPlayMode.turnBased,
      startingSide: Team.coral,
      onChanged: () {},
    );
    final pucks = game.state.pucks
        .where((puck) => slingSideAt(puck.y) == Team.coral)
        .toList();
    game.beginPull(1, pucks[0].x, pucks[0].y);
    game.beginPull(2, pucks[1].x, pucks[1].y);
    game.movePull(1, pucks[0].x, pucks[0].y + 100);
    game.endPull(1);
    game.movePull(2, pucks[1].x, pucks[1].y + 100);
    game.endPull(2);
    expect(pucks[0].speed, greaterThan(0));
    expect(pucks[1].speed, 0);
  });

  test('a turn passes after a real shot, whether it hits a puck or misses', () {
    for (final hit in [false, true]) {
      final game = SlingBoardGame(
        mode: SlingPlayMode.turnBased,
        startingSide: Team.coral,
        onChanged: () {},
      );
      final pucks = game.state.pucks
          .where((puck) => slingSideAt(puck.y) == Team.coral)
          .toList();
      final shooter = pucks[2];
      final target = pucks[0]
        ..x = hit ? shooter.x : 270
        ..y = 400;
      game.beginPull(1, shooter.x, shooter.y);
      game.movePull(1, shooter.x, shooter.y + 100);
      game.endPull(1);
      var targetMoved = false;
      for (var frame = 0; frame < 1500 && game.waitingForPucks; frame++) {
        game.update(1 / 60);
        targetMoved = targetMoved || target.speed > 0;
      }
      expect(targetMoved, hit);
      expect(game.winner, isNull);
      expect(game.waitingForPucks, isFalse);
      expect(game.currentTurn, Team.teal);
    }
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
