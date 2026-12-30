import 'dart:math';
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:sling_puck/game/puck_theme.dart';
import 'package:sling_puck/game/sling_board_physics.dart';
import 'package:sling_puck/game/sling_physics.dart';
import 'package:sling_puck/models/puck_state.dart';

const _bandAnchorInset = 28.0;

enum SlingPlayMode { fireAtWill, turnBased }

class SlingBoardGame extends FlameGame {
  SlingBoardGame({
    required this.onChanged,
    MatchState? initialState,
    this.isHost = true,
    this.localSide,
    this.onLaunch,
    this.mode = SlingPlayMode.fireAtWill,
    Team? startingSide,
  }) : assert(
         mode != SlingPlayMode.turnBased ||
             (isHost && localSide == null && onLaunch == null),
       ),
       state = initialState ?? initialSlingState(),
       currentTurn = mode == SlingPlayMode.turnBased
           ? startingSide ?? (Random().nextBool() ? Team.coral : Team.teal)
           : null {
    if (!isHost) {
      _seenImpacts.addAll(state.impacts.map((impact) => impact.id));
    }
  }

  final VoidCallback onChanged;
  final bool isHost;
  final Team? localSide;
  final SlingPlayMode mode;
  final void Function(String puckId, double x, double y, double dx, double dy)?
  onLaunch;
  MatchState state;
  final Map<int, _Pull> _pulls = {};
  final Map<String, Point<double>> _displayPositions = {};
  final List<_ImpactEffect> _impacts = [];
  final Set<String> _seenImpacts = {};
  int _impactIndex = 0;
  bool effectsEnabled = true;
  Team? winner;
  Team? currentTurn;
  bool waitingForPucks = false;

  @override
  Color backgroundColor() => const Color(0x00000000);

  @override
  void update(double dt) {
    super.update(dt);
    if (effectsEnabled) {
      for (final impact in _impacts) {
        impact.age += max(0, dt);
      }
      _impacts.removeWhere((impact) => impact.age >= _ImpactEffect.duration);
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
    _impactIndex = 0;
    stepSlingPhysics(state, dt, onImpact: _addImpact);
    state.version++;
    state.impacts.removeWhere((impact) => impact.version < state.version - 180);
    winner = slingWinner(state);
    var turnChanged = false;
    if (winner == null &&
        waitingForPucks &&
        state.pucks.every((puck) => !puck.active || puck.speed == 0)) {
      currentTurn = currentTurn == Team.coral ? Team.teal : Team.coral;
      waitingForPucks = false;
      turnChanged = true;
    }
    if (winner != null ||
        turnChanged ||
        pucksOnSide(state, Team.teal) != oldTop) {
      onChanged();
    }
  }

  void beginPull(int pointer, double x, double y) {
    if (winner != null ||
        (mode == SlingPlayMode.turnBased &&
            (waitingForPucks || _pulls.isNotEmpty))) {
      return;
    }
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
        final side = slingSideAt(puck.y);
        if (localSide != null && side != localSide) continue;
        if (mode == SlingPlayMode.turnBased && side != currentTurn) continue;
        if ((puck.y - slingCenter).abs() <=
            puck.radius + slingDividerThickness / 2) {
          return;
        }
        _pulls[pointer] = _Pull(puck, side, x, y, display);
        return;
      }
    }
  }

  void movePull(int pointer, double x, double y) {
    final pull = _pulls[pointer];
    if (pull == null) return;
    final puck = pull.puck;
    final minY = pull.side == Team.teal
        ? wallThickness + puck.radius
        : slingCenter + slingDividerThickness / 2 + puck.radius;
    final maxY = pull.side == Team.teal
        ? slingCenter - slingDividerThickness / 2 - puck.radius
        : fieldHeight - wallThickness - puck.radius;
    final position = Point(
      (pull.origin.x + x - pull.startX).clamp(
        wallThickness + puck.radius,
        fieldWidth - wallThickness - puck.radius,
      ),
      (pull.origin.y + y - pull.startY).clamp(minY, maxY),
    );
    pull.position = position;
  }

  void endPull(int pointer, {bool cancel = false}) {
    final pull = _pulls.remove(pointer);
    if (pull == null ||
        cancel ||
        winner != null ||
        (mode == SlingPlayMode.turnBased &&
            (waitingForPucks || pull.side != currentTurn))) {
      return;
    }
    final puck = pull.puck;
    final stillOnSide = pull.side == Team.teal
        ? puck.y + puck.radius < slingCenter
        : puck.y - puck.radius > slingCenter;
    if (!puck.active || puck.speed > 12 || !stillOnSide) return;
    final position = pull.position;
    if (position == pull.origin) return;
    final stretch = _bandStretch(pull.side, puck, position);
    final offset = stretch > 0
        ? clampPull(
            _bandHorizontalPull(position.x, stretch),
            pull.side == Team.teal ? -stretch : stretch,
          )
        : const Point(0.0, 0.0);
    if (isHost) {
      _placeAndLaunch(puck, position.x, position.y, offset.x, offset.y);
      if (mode == SlingPlayMode.turnBased && stretch > 0) {
        waitingForPucks = true;
        _pulls.clear();
        onChanged();
      }
    } else {
      onLaunch?.call(puck.id, position.x, position.y, offset.x, offset.y);
    }
  }

  void applyNetworkState(MatchState next) {
    if (next.version < state.version) return;
    if (!isHost && next.version > state.version) {
      if (next.impacts.isEmpty) {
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
            _showImpact(position.x, position.y, velocityChange / 2, null);
          }
        }
      }
      for (final impact in next.impacts) {
        if (_seenImpacts.add(impact.id)) {
          for (final element in impact.elements) {
            _showImpact(impact.x, impact.y, impact.speed, element);
          }
        }
      }
      final retainedIds = next.impacts.map((impact) => impact.id).toSet();
      _seenImpacts.retainAll(retainedIds);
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

  bool applyRemoteLaunch(
    String puckId,
    double dx,
    double dy,
    Team side, {
    double? x,
    double? y,
  }) {
    if (!isHost ||
        winner != null ||
        !dx.isFinite ||
        !dy.isFinite ||
        (side == Team.teal ? dy > 0 : dy < 0) ||
        (x == null) != (y == null)) {
      return false;
    }
    final puck = state.pucks.where((item) => item.id == puckId).firstOrNull;
    if (puck == null || !puck.active || puck.speed > 12) return false;
    final onSide = side == Team.teal
        ? puck.y + puck.radius < slingCenter
        : puck.y - puck.radius > slingCenter;
    if (!onSide) return false;
    if (x == null || y == null) {
      if (dy == 0) return false;
      launchPuck(state, puck.id, dx, dy);
      return true;
    }
    final minY = side == Team.teal
        ? wallThickness + puck.radius
        : slingCenter + slingDividerThickness / 2 + puck.radius;
    final maxY = side == Team.teal
        ? slingCenter - slingDividerThickness / 2 - puck.radius
        : fieldHeight - wallThickness - puck.radius;
    if (!x.isFinite ||
        !y.isFinite ||
        x < wallThickness + puck.radius ||
        x > fieldWidth - wallThickness - puck.radius ||
        y < minY ||
        y > maxY ||
        (dy == 0 && dx != 0)) {
      return false;
    }
    final stretch = _bandStretch(side, puck, Point(x, y));
    if ((stretch <= 0 && (dx != 0 || dy != 0)) || (stretch > 0 && dy == 0)) {
      return false;
    }
    _placeAndLaunch(puck, x, y, dx, dy);
    return true;
  }

  void _placeAndLaunch(
    PuckState puck,
    double x,
    double y,
    double dx,
    double dy,
  ) {
    puck.x = x;
    puck.y = y;
    if (dx == 0 && dy == 0) {
      puck.vx = 0;
      puck.vy = 0;
      state.version++;
    } else {
      launchPuck(state, puck.id, dx, dy);
    }
  }

  double _bandY(Team side) => side == Team.teal ? 72.0 : fieldHeight - 72;

  double _bandStretch(Team side, PuckState puck, Point<double> position) =>
      side == Team.teal
      ? _bandY(side) - (position.y - puck.radius)
      : position.y + puck.radius - _bandY(side);

  double _bandHorizontalPull(double x, double stretch) {
    // Combine the pull from both band segments at the release position.
    final left = x - _bandAnchorInset;
    final right = x - (fieldWidth - _bandAnchorInset);
    final leftLength = sqrt(left * left + stretch * stretch);
    final rightLength = sqrt(right * right + stretch * stretch);
    final horizontal =
        (left / leftLength + right / rightLength) /
        (1 / leftLength + 1 / rightLength);
    return horizontal.clamp(-stretch, stretch);
  }

  void _addImpact(double x, double y, double speed, Set<Team>? elements) {
    if (elements == null) {
      if (speed >= 80) _showImpact(x, y, speed, null);
      return;
    }
    state.impacts.add(
      MatchImpact(
        version: state.version,
        index: _impactIndex++,
        x: x,
        y: y,
        speed: speed,
        elements: elements,
      ),
    );
    if (state.impacts.length > 128) state.impacts.removeAt(0);
    for (final element in elements) {
      _showImpact(x, y, speed, element);
    }
  }

  void _showImpact(double x, double y, double speed, Team? element) {
    if (!effectsEnabled) return;
    if (_impacts.length >= 64) _impacts.removeAt(0);
    _impacts.add(_ImpactEffect(x, y, speed, element));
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
      final y = _bandY(side);
      final path = Path()..moveTo(_bandAnchorInset, y);
      _Pull? activePull;
      for (final pull in _pulls.values) {
        if (pull.side == side &&
            _bandStretch(side, pull.puck, pull.position) > 0) {
          activePull = pull;
          break;
        }
      }
      if (activePull != null) {
        final position = activePull.position;
        path.lineTo(
          position.x,
          position.y +
              (side == Team.teal
                  ? -activePull.puck.radius
                  : activePull.puck.radius),
        );
      }
      path.lineTo(fieldWidth - _bandAnchorInset, y);
      canvas.drawPath(path, band);
      canvas.drawCircle(Offset(_bandAnchorInset, y), 5, band);
      canvas.drawCircle(Offset(fieldWidth - _bandAnchorInset, y), 5, band);
    }
  }

  void _drawPucks(Canvas canvas) {
    for (final puck in state.pucks.where((puck) => puck.active)) {
      final activePull = _pulls.values.where((pull) => pull.puck == puck);
      final position = activePull.isEmpty
          ? puckDisplayPosition(puck)
          : activePull.first.position;
      final center = Offset(position.x, position.y);
      final element = slingSideAt(position.y);
      canvas.drawCircle(
        center.translate(0, 3),
        puck.radius + 1,
        Paint()..color = const Color(0x66000000),
      );
      canvas.drawCircle(
        center,
        puck.radius,
        Paint()..color = puckColor(element),
      );
      canvas.drawCircle(
        center,
        puck.radius - 3,
        Paint()
          ..color = const Color(0x99ffffff)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      final mark = Paint()
        ..color = const Color(0xbbffffff)
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round;
      if (element == Team.teal) {
        for (var i = 0; i < 3; i++) {
          final angle = i * pi / 3;
          final direction =
              Offset(cos(angle), sin(angle)) * (puck.radius * 0.4);
          canvas.drawLine(center - direction, center + direction, mark);
        }
      } else {
        final size = puck.radius * 0.55;
        final flame = Path()
          ..moveTo(center.dx, center.dy - size)
          ..cubicTo(
            center.dx + size * 0.15,
            center.dy - size * 0.4,
            center.dx + size * 0.65,
            center.dy,
            center.dx + size * 0.45,
            center.dy + size * 0.45,
          )
          ..quadraticBezierTo(
            center.dx,
            center.dy + size,
            center.dx - size * 0.45,
            center.dy + size * 0.45,
          )
          ..quadraticBezierTo(
            center.dx - size * 0.8,
            center.dy,
            center.dx,
            center.dy - size,
          )
          ..close();
        canvas.drawPath(flame, mark);
      }
    }
  }

  void _drawImpacts(Canvas canvas) {
    for (final impact in _impacts) {
      final progress = impact.age / _ImpactEffect.duration;
      final opacity = ((1 - progress) * 210).round().clamp(0, 255);
      final radius = (8 + 22 * progress) * impact.scale;
      final center = Offset(impact.x, impact.y);
      if (impact.element == Team.coral) {
        _drawFire(canvas, center, radius, opacity);
        continue;
      }
      if (impact.element == Team.teal) {
        _drawFrost(canvas, center, radius, opacity);
        continue;
      }
      final color = impact.y < slingCenter ? iceColor : fireColor;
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

  void _drawFire(Canvas canvas, Offset center, double radius, int opacity) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(radius / 20);
    final flame = Path()
      ..moveTo(0, -26)
      ..cubicTo(2, -13, 16, -12, 14, 2)
      ..cubicTo(13, 12, 6, 18, 0, 18)
      ..cubicTo(-9, 18, -15, 11, -14, 2)
      ..cubicTo(-13, -7, -4, -12, 0, -26)
      ..close();
    canvas.drawPath(flame, Paint()..color = fireColor.withAlpha(opacity));
    final core = Path()
      ..moveTo(1, -8)
      ..quadraticBezierTo(10, 4, 5, 12)
      ..quadraticBezierTo(0, 18, -5, 12)
      ..quadraticBezierTo(-9, 5, 1, -8)
      ..close();
    canvas.drawPath(
      core,
      Paint()..color = Color.fromARGB(opacity, 255, 224, 110),
    );
    canvas.restore();
  }

  void _drawFrost(Canvas canvas, Offset center, double radius, int opacity) {
    final frost = Paint()
      ..color = iceColor.withAlpha(opacity)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 6; i++) {
      final angle = i * pi / 3;
      final direction = Offset(cos(angle), sin(angle));
      final tip = center + direction * radius;
      canvas.drawLine(center, tip, frost);
      final branch = center + direction * (radius * 0.62);
      for (final turn in [-1, 1]) {
        final branchAngle = angle + turn * pi / 3;
        canvas.drawLine(
          branch,
          branch - Offset(cos(branchAngle), sin(branchAngle)) * (radius * 0.28),
          frost,
        );
      }
    }
    canvas.drawCircle(
      center,
      radius * 0.12,
      Paint()..color = Color.fromARGB(opacity, 255, 255, 255),
    );
  }
}

class _ImpactEffect {
  _ImpactEffect(this.x, this.y, double speed, this.element)
    : scale = (speed / 450).clamp(0.7, 1.4);

  static const duration = 0.6;
  final double x;
  final double y;
  final double scale;
  final Team? element;
  double age = 0;
}

class _Pull {
  _Pull(this.puck, this.side, this.startX, this.startY, this.origin)
    : position = origin;

  PuckState puck;
  final Team side;
  final double startX;
  final double startY;
  final Point<double> origin;
  Point<double> position;
}
