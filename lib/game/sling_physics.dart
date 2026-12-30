import 'dart:math';

import 'package:sling_puck/models/puck_state.dart';

const fieldWidth = 360.0;
const fieldHeight = 620.0;
const goalLeft = 124.0;
const goalRight = 236.0;
const wallThickness = 10.0;
const winningScore = 4;

const _frictionPerSecond = 0.42;
const _restitution = 0.84;
const _maxSpeed = 980.0;
const _substeps = 3;

typedef PuckImpactCallback = void Function(
  double x,
  double y,
  double speed,
  Set<Team>? elements,
);

List<Team> stepPhysics(MatchState state, double elapsedSeconds) {
  final delta = min(elapsedSeconds, 1 / 30) / _substeps;
  final scored = <Team>[];

  for (var step = 0; step < _substeps; step++) {
    for (final puck in state.pucks) {
      if (!puck.active) continue;
      puck.x += puck.vx * delta;
      puck.y += puck.vy * delta;

      final damping = pow(_frictionPerSecond, delta).toDouble();
      puck.vx *= damping;
      puck.vy *= damping;
      if (puck.speed < 2) {
        puck.vx = 0;
        puck.vy = 0;
      }

      if (puck.x - puck.radius < wallThickness) {
        puck.x = wallThickness + puck.radius;
        puck.vx = puck.vx.abs() * _restitution;
      } else if (puck.x + puck.radius > fieldWidth - wallThickness) {
        puck.x = fieldWidth - wallThickness - puck.radius;
        puck.vx = -puck.vx.abs() * _restitution;
      }

      final insideGoal =
          puck.x > goalLeft + puck.radius / 3 &&
          puck.x < goalRight - puck.radius / 3;
      if (puck.y - puck.radius < wallThickness && !insideGoal) {
        puck.y = wallThickness + puck.radius;
        puck.vy = puck.vy.abs() * _restitution;
      } else if (puck.y + puck.radius > fieldHeight - wallThickness &&
          !insideGoal) {
        puck.y = fieldHeight - wallThickness - puck.radius;
        puck.vy = -puck.vy.abs() * _restitution;
      } else if (puck.y + puck.radius < 0) {
        puck.active = false;
        if (puck.team == Team.teal) {
          scored.add(Team.coral);
        }
      } else if (puck.y - puck.radius > fieldHeight) {
        puck.active = false;
        if (puck.team == Team.coral) {
          scored.add(Team.teal);
        }
      }
    }

    resolvePuckCollisions(state.pucks);
  }
  for (final team in scored) {
    state.scores[team] = state.scores[team]! + 1;
  }
  state.version++;
  return scored;
}

void resolvePuckCollisions(
  List<PuckState> pucks, {
  PuckImpactCallback? onImpact,
  Team Function(PuckState puck)? elementForPuck,
}) {
  for (var firstIndex = 0; firstIndex < pucks.length; firstIndex++) {
    final first = pucks[firstIndex];
    if (!first.active) continue;
    for (
      var secondIndex = firstIndex + 1;
      secondIndex < pucks.length;
      secondIndex++
    ) {
      final second = pucks[secondIndex];
      if (!second.active) continue;
      final dx = second.x - first.x;
      final dy = second.y - first.y;
      final minimumDistance = first.radius + second.radius;
      final squaredDistance = dx * dx + dy * dy;
      if (squaredDistance >= minimumDistance * minimumDistance) continue;

      final distance = sqrt(squaredDistance).clamp(0.001, double.infinity);
      final normalX = dx / distance;
      final normalY = dy / distance;
      final overlap = minimumDistance - distance;

      first.x -= normalX * overlap / 2;
      first.y -= normalY * overlap / 2;
      second.x += normalX * overlap / 2;
      second.y += normalY * overlap / 2;

      final relativeVelocityX = second.vx - first.vx;
      final relativeVelocityY = second.vy - first.vy;
      final relativeVelocity =
          relativeVelocityX * normalX + relativeVelocityY * normalY;

      if (relativeVelocity >= 0) continue;

      if (onImpact != null) {
        final firstApproach = max(0.0, first.vx * normalX + first.vy * normalY);
        final secondApproach = max(
          0.0,
          -(second.vx * normalX + second.vy * normalY),
        );
        final elements = <Team>{
          if (firstApproach >= secondApproach)
            elementForPuck?.call(first) ?? first.team,
          if (secondApproach >= firstApproach)
            elementForPuck?.call(second) ?? second.team,
        };
        onImpact(
          (first.x + second.x) / 2,
          (first.y + second.y) / 2,
          -relativeVelocity,
          elements,
        );
      }

      final impulse = -(1 + _restitution) * relativeVelocity / 2;
      first.vx -= impulse * normalX;
      first.vy -= impulse * normalY;
      second.vx += impulse * normalX;
      second.vy += impulse * normalY;
    }
  }

  for (final puck in pucks) {
    if (puck.speed > _maxSpeed) {
      final factor = _maxSpeed / puck.speed;
      puck.vx *= factor;
      puck.vy *= factor;
    }
  }
}

Point<double> clampPull(double dx, double dy, {double maximum = 92}) {
  final length = sqrt(dx * dx + dy * dy);
  if (length <= maximum) return Point(dx, dy);
  return Point(dx / length * maximum, dy / length * maximum);
}

void launchPuck(MatchState state, String puckId, double dx, double dy) {
  final pull = clampPull(dx, dy);
  for (final puck in state.pucks) {
    if (puck.id == puckId && puck.active) {
      puck.vx = -pull.x * 10.2;
      puck.vy = -pull.y * 10.2;
      state.version++;
      return;
    }
  }
}
