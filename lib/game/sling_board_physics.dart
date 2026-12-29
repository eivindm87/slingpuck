import 'dart:math';

import 'package:sling_puck/game/sling_physics.dart';
import 'package:sling_puck/models/puck_state.dart';

const slingCenter = fieldHeight / 2;
const slingGateLeft = 148.0;
const slingGateRight = 212.0;
const slingDividerThickness = 14.0;
const slingPucksPerSide = 5;

Point<double> slingBoardPosition(double x, double y, {required bool rotated}) =>
    rotated ? Point(fieldWidth - x, fieldHeight - y) : Point(x, y);

MatchState initialSlingState() {
  final pucks = <PuckState>[];
  for (var i = 0; i < slingPucksPerSide; i++) {
    final x = 70.0 + i * 55;
    pucks.add(
      PuckState(
        id: 'top-$i',
        team: Team.teal,
        seat: 1,
        x: x,
        y: 145,
        radius: 16,
      ),
    );
    pucks.add(
      PuckState(
        id: 'bottom-$i',
        team: Team.coral,
        seat: 0,
        x: x,
        y: fieldHeight - 145,
        radius: 16,
      ),
    );
  }
  return MatchState(pucks: pucks);
}

int pucksOnSide(MatchState state, Team side) => state.pucks
    .where(
      (puck) =>
          puck.active &&
          (side == Team.teal ? puck.y < slingCenter : puck.y >= slingCenter),
    )
    .length;

Team? slingWinner(MatchState state) {
  final active = state.pucks.where((puck) => puck.active).toList();
  if (active.isEmpty) return null;
  final topClear = active.every((puck) => puck.y - puck.radius > slingCenter);
  final bottomClear = active.every(
    (puck) => puck.y + puck.radius < slingCenter,
  );
  if (topClear) return Team.teal;
  if (bottomClear) return Team.coral;
  return null;
}

void stepSlingPhysics(MatchState state, double elapsedSeconds) {
  const substeps = 4;
  const restitution = 0.84;
  final delta = max(0.0, min(elapsedSeconds, 1 / 30)) / substeps;
  for (var step = 0; step < substeps; step++) {
    for (final puck in state.pucks) {
      if (!puck.active) continue;
      final previousY = puck.y;
      puck.x += puck.vx * delta;
      puck.y += puck.vy * delta;
      final damping = pow(0.42, delta).toDouble();
      puck.vx *= damping;
      puck.vy *= damping;
      if (puck.speed < 2) {
        puck.vx = 0;
        puck.vy = 0;
      }
      _keepInBoard(puck, restitution);
      _collideDivider(puck, previousY, 0, slingGateLeft, restitution);
      _collideDivider(puck, previousY, slingGateRight, fieldWidth, restitution);
    }
    resolvePuckCollisions(state.pucks);
    for (final puck in state.pucks.where((puck) => puck.active)) {
      _keepInBoard(puck, restitution);
      _collideDivider(puck, puck.y, 0, slingGateLeft, restitution);
      _collideDivider(puck, puck.y, slingGateRight, fieldWidth, restitution);
    }
  }
}

void _keepInBoard(PuckState puck, double restitution) {
  final left = wallThickness + puck.radius;
  final right = fieldWidth - wallThickness - puck.radius;
  final top = wallThickness + puck.radius;
  final bottom = fieldHeight - wallThickness - puck.radius;
  if (puck.x < left) {
    puck.x = left;
    puck.vx = puck.vx.abs() * restitution;
  } else if (puck.x > right) {
    puck.x = right;
    puck.vx = -puck.vx.abs() * restitution;
  }
  if (puck.y < top) {
    puck.y = top;
    puck.vy = puck.vy.abs() * restitution;
  } else if (puck.y > bottom) {
    puck.y = bottom;
    puck.vy = -puck.vy.abs() * restitution;
  }
}

void _collideDivider(
  PuckState puck,
  double previousY,
  double left,
  double right,
  double restitution,
) {
  final top = slingCenter - slingDividerThickness / 2;
  final bottom = slingCenter + slingDividerThickness / 2;
  final nearestX = puck.x.clamp(left, right);
  final nearestY = puck.y.clamp(top, bottom);
  var dx = puck.x - nearestX;
  var dy = puck.y - nearestY;
  final distanceSquared = dx * dx + dy * dy;
  if (distanceSquared >= puck.radius * puck.radius) return;

  var distance = sqrt(distanceSquared);
  if (distance == 0) {
    dx = 0;
    dy = previousY < slingCenter ? -1 : 1;
    distance = 1;
    puck.y = dy < 0 ? top - puck.radius : bottom + puck.radius;
  } else {
    dx /= distance;
    dy /= distance;
    final overlap = puck.radius - distance;
    puck.x += dx * overlap;
    puck.y += dy * overlap;
  }
  final velocity = puck.vx * dx + puck.vy * dy;
  if (velocity < 0) {
    puck.vx -= (1 + restitution) * velocity * dx;
    puck.vy -= (1 + restitution) * velocity * dy;
  }
}
