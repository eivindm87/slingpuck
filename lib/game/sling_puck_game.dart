import 'dart:math';
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:sling_puck/game/sling_physics.dart';
import 'package:sling_puck/models/puck_state.dart';

class SlingPuckGame extends FlameGame {
  SlingPuckGame({
    required MatchState initialState,
    required this.isHost,
    required this.localSeat,
    this.allowBothSeats = false,
    required this.onLaunch,
    required this.onStateChanged,
  }) : state = initialState;

  MatchState state;
  final bool isHost;
  final int localSeat;
  final bool allowBothSeats;
  final void Function(String puckId, double dx, double dy) onLaunch;
  final void Function(MatchState state) onStateChanged;

  PuckState? _draggedPuck;
  Point<double> _pull = const Point(0, 0);
  bool finished = false;

  @override
  Color backgroundColor() => const Color(0x00000000);

  @override
  void update(double dt) {
    super.update(dt);
    if (!isHost || finished) return;
    final scored = stepPhysics(state, dt);
    if (scored.isNotEmpty) {
      if ((state.scores[Team.coral] ?? 0) >= winningScore ||
          (state.scores[Team.teal] ?? 0) >= winningScore) {
        finished = true;
      }
      onStateChanged(state);
    }
  }

  @override
  void render(Canvas canvas) {
    final scaleX = size.x / fieldWidth;
    final scaleY = size.y / fieldHeight;
    canvas.save();
    canvas.scale(scaleX, scaleY);
    _drawField(canvas);
    _drawPucks(canvas);
    canvas.restore();
    super.render(canvas);
  }

  void applyNetworkState(MatchState next) {
    if (next.version < state.version) return;
    state = next.copy();
    _draggedPuck = null;
    _pull = const Point(0, 0);
  }

  PuckState? beginDrag(double x, double y) {
    if (finished) return null;
    for (final puck in state.pucks.reversed) {
      if (!puck.active ||
          (!allowBothSeats && puck.seat != localSeat) ||
          puck.speed > 12) {
        continue;
      }
      final dx = x - puck.x;
      final dy = y - puck.y;
      if (sqrt(dx * dx + dy * dy) <= puck.radius + 10) {
        _draggedPuck = puck;
        _pull = const Point(0, 0);
        return puck;
      }
    }
    return null;
  }

  void dragBy(double dx, double dy) {
    if (_draggedPuck == null) return;
    _pull = clampPull(dx, dy);
  }

  void finishDrag() {
    final puck = _draggedPuck;
    final pull = _pull;
    _draggedPuck = null;
    _pull = const Point(0, 0);
    if (puck == null || (pull.x == 0 && pull.y == 0)) return;
    if (isHost) {
      final current = state.pucks.where((item) => item.id == puck.id).firstOrNull;
      if (current == null || current.speed > 12 || !current.active) return;
      launchPuck(state, current.id, pull.x, pull.y);
      onStateChanged(state);
    }
    onLaunch(puck.id, pull.x, pull.y);
  }

  void _drawField(Canvas canvas) {
    final background = Paint()..color = const Color(0xff25525a);
    final wall = Paint()..color = const Color(0xff0b2027);
    final guide = Paint()
      ..color = const Color(0x665b8688)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final pocket = Paint()..color = const Color(0xff112f36);

    canvas.drawRect(const Rect.fromLTWH(0, 0, fieldWidth, fieldHeight), background);
    canvas.drawRect(const Rect.fromLTWH(0, 0, wallThickness, fieldHeight), wall);
    canvas.drawRect(
      const Rect.fromLTWH(fieldWidth - wallThickness, 0, wallThickness, fieldHeight),
      wall,
    );
    canvas.drawRect(const Rect.fromLTWH(0, 0, goalLeft, wallThickness), wall);
    canvas.drawRect(
      const Rect.fromLTWH(goalRight, 0, fieldWidth - goalRight, wallThickness),
      wall,
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, fieldHeight - wallThickness, goalLeft, wallThickness),
      wall,
    );
    canvas.drawRect(
      const Rect.fromLTWH(
        goalRight,
        fieldHeight - wallThickness,
        fieldWidth - goalRight,
        wallThickness,
      ),
      wall,
    );
    canvas.drawRect(
      const Rect.fromLTWH(goalLeft, -20, goalRight - goalLeft, 34),
      pocket,
    );
    canvas.drawRect(
      const Rect.fromLTWH(
        goalLeft,
        fieldHeight - 14,
        goalRight - goalLeft,
        34,
      ),
      pocket,
    );
    canvas.drawLine(
      const Offset(22, fieldHeight / 2),
      const Offset(fieldWidth - 22, fieldHeight / 2),
      guide,
    );
    canvas.drawCircle(
      const Offset(fieldWidth / 2, fieldHeight / 2),
      42,
      guide,
    );
  }

  void _drawPucks(Canvas canvas) {
    final shadow = Paint()..color = const Color(0x55000000);
    final highlight = Paint()..color = const Color(0x55ffffff);
    final ring = Paint()
      ..color = const Color(0x55ffffff)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;

    for (final puck in state.pucks) {
      if (!puck.active) continue;
      final color = puck.team == Team.coral
          ? const Color(0xffff5c56)
          : const Color(0xff20c7b7);
      final center = Offset(puck.x, puck.y);
      canvas.drawCircle(center.translate(0, 4), puck.radius + 2, shadow);
      canvas.drawCircle(center, puck.radius, Paint()..color = color);
      canvas.drawCircle(center, puck.radius, ring);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(puck.x, puck.y - 7),
          width: puck.radius * 0.9,
          height: puck.radius * 0.32,
        ),
        highlight,
      );
    }

    final puck = _draggedPuck;
    if (puck != null) {
      canvas.drawLine(
        Offset(puck.x - _pull.x, puck.y - _pull.y),
        Offset(puck.x, puck.y),
        Paint()
          ..color = const Color(0xfff6c85f)
          ..strokeWidth = 4,
      );
    }
  }
}
