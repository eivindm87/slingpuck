import 'package:flutter_test/flutter_test.dart';
import 'package:sling_puck/game/sling_physics.dart';
import 'package:sling_puck/models/puck_state.dart';

void main() {
  test('initial state contains four pucks per player', () {
    final state = MatchState.initial();
    expect(state.pucks.where((puck) => puck.seat == 0), hasLength(4));
    expect(state.pucks.where((puck) => puck.seat == 1), hasLength(4));
  });

  test('top and bottom goals award the correct team', () {
    final top = MatchState.initial();
    top.pucks.clear();
    top.pucks.add(
      PuckState(
        id: 'top',
        team: Team.teal,
        seat: 1,
        x: 180,
        y: -20,
        vy: -10,
      ),
    );
    expect(stepPhysics(top, 1 / 60), contains(Team.coral));

    final bottom = MatchState.initial();
    bottom.pucks.clear();
    bottom.pucks.add(
      PuckState(
        id: 'bottom',
        team: Team.coral,
        seat: 0,
        x: 180,
        y: 640,
        vy: 10,
      ),
    );
    expect(stepPhysics(bottom, 1 / 60), contains(Team.teal));
  });

  test('walls bounce pucks inward', () {
    final state = MatchState.initial();
    final puck = state.pucks.first;
    state.pucks.removeWhere((item) => item != puck);
    puck.x = 12;
    puck.vx = -600;
    stepPhysics(state, 1 / 60);
    expect(puck.vx, greaterThan(0));
  });

  test('launch clamps oversized pulls', () {
    final state = MatchState.initial();
    final puck = state.pucks.last;
    launchPuck(state, puck.id, 300, 400);
    final speed = puck.speed;
    expect(speed, closeTo(92 * 10.2, 0.001));
  });
}
