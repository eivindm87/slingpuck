import 'dart:math';
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:sling_puck/game/sling_board_physics.dart';
import 'package:sling_puck/game/sling_physics.dart';
import 'package:sling_puck/models/puck_state.dart';

class SlingBoardGame extends FlameGame {
  SlingBoardGame({
    required this.onChanged,
    MatchState? initialState,
    this.isHost = true,
    this.localSide,
    this.onLaunch,
  }) : state = initialState ?? initialSlingState();

  final VoidCallback onChanged;
  final bool isHost;
  final Team? localSide;
  final void Function(String puckId, double dx, double dy)? onLaunch;
  MatchState state;
  final Map<int, _Pull> _pulls = {};
  final Map<String, Point<double>> _displayPositions = {};
  final List<_ImpactSplash> _impacts = [];
  bool effectsEnabled = true;
  Team? winner;

  @override
  Color backgroundColor() => const Color(0x00000000);

  @override
  void update(double dt) {
    super.update(dt);
    if (effectsEnabled) {
      for (final impact in _impacts) {
        impact.age += max(0, dt);
      }
      _impacts.removeWhere((impact) => impact.age >= _ImpactSplash.duration);
    } else {
      _impacts.clear();
    }
    if (!isHost) {
      final factor = 1 - exp(-max(0, dt) * 20);
      for (final puck in state.pucks) {
        final current = puckDisplayPosition(puck);
        _displayPositions[puck.id] = Point(
          current.x + (puck.x - current.x) * factor,
          current.y + (puck.y - current.y) * factor,
        );
      }
      return;
    }
    if (winner != null) return;
    final oldTop = pucksOnSide(state, Team.teal);
    stepSlingPhysics(state, dt, onImpact: _addImpact);
    state.version++;
    winner = slingWinner(state);
    if (winner != null || pucksOnSide(state, Team.teal) != oldTop) {
      onChanged();
    }
  }

  void beginPull(int pointer, double x, double y) {
    if (winner != null) return;
    for (final puck in state.pucks.reversed) {
      if (!puck.active ||
          puck.speed > 12 ||
          _pulls.values.any((pull) => pull.puck == puck)) {
        continue;
      }
      final display = puckDisplayPosition(puck);
      final dx = x - display.x;
      final dy = y - display.y;
      if (sqrt(dx * dx + dy * dy) <= puck.radius + 10) {
        final side = puck.y < slingCenter ? Team.teal : Team.coral;
        if (localSide != null && side != localSide) continue;
        if ((puck.y - slingCenter).abs() <=
            puck.radius + slingDividerThickness / 2) {
          return;
        }
        _pulls[pointer] = _Pull(puck, side, x, y);
        return;
      }
    }
  }

  void movePull(int pointer, double x, double y) {
    final pull = _pulls[pointer];
    if (pull == null) return;
    final dy = y - pull.startY;
    if ((pull.side == Team.teal && dy >= 0) ||
        (pull.side == Team.coral && dy <= 0)) {
      pull.offset = const Point(0, 0);
    } else {
      pull.offset = clampPull(x - pull.startX, dy);
    }
  }

  void endPull(int pointer, {bool cancel = false}) {
    final pull = _pulls.remove(pointer);
    if (pull == null || cancel || winner != null) return;
    final puck = pull.puck;
    final stillOnSide = pull.side == Team.teal
        ? puck.y + puck.radius < slingCenter
        : puck.y - puck.radius > slingCenter;
    if (!puck.active || puck.speed > 12 || !stillOnSide) return;
    if (pull.offset.x == 0 && pull.offset.y == 0) return;
    if (isHost) {
      launchPuck(state, puck.id, pull.offset.x, pull.offset.y);
    } else {
      onLaunch?.call(puck.id, pull.offset.x, pull.offset.y);
    }
  }

  void applyNetworkState(MatchState next) {
    if (next.version < state.version) return;
    if (!isHost && next.version > state.version) {
      final previous = {for (final puck in state.pucks) puck.id: puck};
      for (final puck in next.pucks) {
        final old = previous[puck.id];
        if (old == null || !old.active || !puck.active || old.speed < 60) {
          continue;
        }
        final velocityChange = sqrt(
          pow(puck.vx - old.vx, 2) + pow(puck.vy - old.vy, 2),
        );
        if (velocityChange >= 150) {
          final position = puckDisplayPosition(old);
          _addImpact(position.x, position.y, velocityChange / 2);
        }
      }
    }
    for (final puck in state.pucks) {
      _displayPositions.putIfAbsent(puck.id, () => Point(puck.x, puck.y));
    }
    state = next.copy();
    final puckIds = state.pucks.map((puck) => puck.id).toSet();
    _displayPositions.removeWhere((id, _) => !puckIds.contains(id));
    _pulls.removeWhere((_, pull) {
      final puck = state.pucks
          .where((item) => item.id == pull.puck.id)
          .firstOrNull;
      if (puck == null || !puck.active || puck.speed > 12) return true;
      final onSameSide = pull.side == Team.teal
          ? puck.y + puck.radius < slingCenter
          : puck.y - puck.radius > slingCenter;
      if (!onSameSide) return true;
      pull.puck = puck;
      return false;
    });
    onChanged();
  }

  Point<double> puckDisplayPosition(PuckState puck) => isHost
      ? Point(puck.x, puck.y)
      : _displayPositions[puck.id] ?? Point(puck.x, puck.y);

  bool applyRemoteLaunch(String puckId, double dx, double dy, Team side) {
    if (!isHost ||
        winner != null ||
        !dx.isFinite ||
        !dy.isFinite ||
        (side == Team.teal ? dy >= 0 : dy <= 0)) {
      return false;
    }
    final puck = state.pucks.where((item) => item.id == puckId).firstOrNull;
    if (puck == null || !puck.active || puck.speed > 12) return false;
    final onSide = side == Team.teal
        ? puck.y + puck.radius < slingCenter
        : puck.y - puck.radius > slingCenter;
    if (!onSide) return false;
    launchPuck(state, puck.id, dx, dy);
    return true;
  }

  void _addImpact(double x, double y, double speed) {
    if (!effectsEnabled || speed < 80) return;
    if (_impacts.length >= 24) _impacts.removeAt(0);
    _impacts.add(_ImpactSplash(x, y, speed));
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.scale(size.x / fieldWidth, size.y / fieldHeight);
    _drawBoard(canvas);
    _drawBands(canvas);
    _drawPucks(canvas);
    _drawImpacts(canvas);
    canvas.restore();
    super.render(canvas);
  }

  void _drawBoard(Canvas canvas) {
    final wood = Paint()..color = const Color(0xff754329);
    final surface = Paint()..color = const Color(0xffd9aa70);
    final grain = Paint()
      ..color = const Color(0x1f754329)
      ..strokeWidth = 2;
    canvas.drawRect(const Rect.fromLTWH(0, 0, fieldWidth, fieldHeight), wood);
    canvas.drawRect(
      const Rect.fromLTWH(
        wallThickness,
        wallThickness,
        fieldWidth - 2 * wallThickness,
        fieldHeight - 2 * wallThickness,
      ),
      surface,
    );
    for (var y = 52.0; y < fieldHeight; y += 84) {
      canvas.drawLine(Offset(12, y), Offset(fieldWidth - 12, y), grain);
    }
    final divider = Paint()..color = const Color(0xff754329);
    final top = slingCenter - slingDividerThickness / 2;
    canvas.drawRect(
      Rect.fromLTRB(0, top, slingGateLeft, top + slingDividerThickness),
      divider,
    );
    canvas.drawRect(
      Rect.fromLTRB(
        slingGateRight,
        top,
        fieldWidth,
        top + slingDividerThickness,
      ),
      divider,
    );
  }

  void _drawBands(Canvas canvas) {
    final band = Paint()
      ..color = const Color(0xff392a22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final side in Team.values) {
      final y = side == Team.teal ? 72.0 : fieldHeight - 72;
      final path = Path()..moveTo(28, y);
      _Pull? activePull;
      for (final pull in _pulls.values) {
        if (pull.side == side && pull.offset.y != 0) {
          activePull = pull;
          break;
        }
      }
      if (activePull != null) {
        final position = puckDisplayPosition(activePull.puck);
        path.lineTo(
          position.x + activePull.offset.x,
          position.y + activePull.offset.y,
        );
      }
      path.lineTo(fieldWidth - 28, y);
      canvas.drawPath(path, band);
      canvas.drawCircle(Offset(28, y), 5, band);
      canvas.drawCircle(Offset(fieldWidth - 28, y), 5, band);
    }
  }

  void _drawPucks(Canvas canvas) {
    for (final puck in state.pucks.where((puck) => puck.active)) {
      final position = puckDisplayPosition(puck);
      final center = Offset(position.x, position.y);
      final side = puck.y < slingCenter ? Team.teal : Team.coral;
      canvas.drawCircle(
        center.translate(0, 3),
        puck.radius + 1,
        Paint()..color = const Color(0x66000000),
      );
      canvas.drawCircle(
        center,
        puck.radius,
        Paint()
          ..color = side == Team.teal
              ? const Color(0xff188d86)
              : const Color(0xffcb5144),
      );
      canvas.drawCircle(
        center,
        puck.radius - 3,
        Paint()
          ..color = const Color(0x99ffffff)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  void _drawImpacts(Canvas canvas) {
    for (final impact in _impacts) {
      final progress = impact.age / _ImpactSplash.duration;
      final opacity = ((1 - progress) * 210).round().clamp(0, 255);
      final color = impact.y < slingCenter
          ? const Color(0xff47e0d1)
          : const Color(0xffff8269);
      final radius = (8 + 22 * progress) * impact.scale;
      final center = Offset(impact.x, impact.y);
      final ring = Paint()
        ..color = color.withAlpha(opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * (1 - progress);
      canvas.drawCircle(center, radius, ring);
      final droplets = Paint()..color = color.withAlpha(opacity);
      for (var i = 0; i < 7; i++) {
        final angle = i * 2 * pi / 7 + impact.x / 40;
        final distance = radius * (1.1 + (i % 3) * 0.18);
        final point = center + Offset(cos(angle), sin(angle)) * distance;
        canvas.drawCircle(point, (3.4 - 2 * progress) * impact.scale, droplets);
      }
    }
  }
}

class _ImpactSplash {
  _ImpactSplash(this.x, this.y, double speed)
    : scale = (speed / 450).clamp(0.7, 1.4);

  static const duration = 0.42;
  final double x;
  final double y;
  final double scale;
  double age = 0;
}

class _Pull {
  _Pull(this.puck, this.side, this.startX, this.startY);

  PuckState puck;
  final Team side;
  final double startX;
  final double startY;
  Point<double> offset = const Point(0, 0);
}
