import 'dart:async';

import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sling_puck/data/supabase_service.dart';
import 'package:sling_puck/game/sling_physics.dart';
import 'package:sling_puck/game/sling_puck_game.dart';
import 'package:sling_puck/models/match_room.dart';
import 'package:sling_puck/models/puck_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    required this.session,
    required this.room,
    required this.onRoom,
    required this.onExit,
    super.key,
  });

  final Session session;
  final MatchRoom room;
  final ValueChanged<MatchRoom> onRoom;
  final VoidCallback onExit;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late MatchRoom _room;
  late final SupabaseService _service;
  late final SlingPuckGame _game;
  RealtimeChannel? _channel;
  Timer? _publishTimer;
  Timer? _eventTimer;
  Offset? _dragStart;
  bool _publishing = false;
  bool _consuming = false;
  String? _error;

  bool get _isHost => _room.hostId == widget.session.user.id;

  @override
  void initState() {
    super.initState();
    _room = widget.room;
    _service = SupabaseService(Supabase.instance.client);
    _game = SlingPuckGame(
      initialState: _room.state.copy(),
      isHost: _isHost,
      localSeat: _room.seatFor(widget.session.user.id),
      onLaunch: _submitLaunch,
      onStateChanged: (_) {
        if (mounted) setState(() {});
      },
    );
    _watchRealtime();
    if (_isHost) {
      if (_room.state.version == 0) {
        _game.state = MatchState.initial();
        _publish();
      }
      _publishTimer =
          Timer.periodic(const Duration(milliseconds: 100), (_) => _publish());
      _eventTimer =
          Timer.periodic(const Duration(milliseconds: 750), (_) => _consumeEvents());
      _consumeEvents();
    }
  }

  @override
  void dispose() {
    _publishTimer?.cancel();
    _eventTimer?.cancel();
    if (_channel != null) Supabase.instance.client.removeChannel(_channel!);
    super.dispose();
  }

  void _watchRealtime() {
    _channel = _service.watchRoom(
      _room,
      onRoom: _onRoom,
      onEvent: _consumeEvents,
    );
  }

  void _onRoom(MatchRoom next) {
    if (!mounted) return;
    setState(() {
      _room = next;
      _game.finished = next.status == RoomStatus.finished ||
          next.status == RoomStatus.cancelled;
      if (!_isHost) _game.applyNetworkState(next.state);
    });
    widget.onRoom(next);
  }

  Future<void> _publish() async {
    if (_publishing || !_isHost || _room.status != RoomStatus.active) return;
    _publishing = true;
    try {
      final coral = _game.state.scores[Team.coral] ?? 0;
      final teal = _game.state.scores[Team.teal] ?? 0;
      String? winnerId;
      if (coral >= winningScore) winnerId = _room.hostId;
      if (teal >= winningScore) winnerId = _room.guestId;
      await _service.publishState(
        _room.id,
        _game.state.copy(),
        winnerId: winnerId,
      );
      if (winnerId != null) {
        _game.finished = true;
        await _service.finalizeMatch(_room.id, winnerId);
      }
    } on Object catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      _publishing = false;
    }
  }

  Future<void> _consumeEvents() async {
    if (!_isHost || _room.guestId == null || _consuming) return;
    _consuming = true;
    try {
      final events =
          await _service.consumeGuestLaunches(_room.id, _room.guestId!);
      for (final event in events) {
        final payload = Map<String, dynamic>.from(event['payload'] as Map);
        final puck = _game.state.pucks
            .where((item) => item.id == payload['puck_id'])
            .firstOrNull;
        final dx = (payload['dx'] as num?)?.toDouble();
        final dy = (payload['dy'] as num?)?.toDouble();
        if (puck != null &&
            puck.seat == 1 &&
            puck.active &&
            puck.speed <= 12 &&
            dx != null &&
            dy != null) {
          launchPuck(_game.state, puck.id, dx, dy);
        }
        await _service.markEventProcessed((event['id'] as num).toInt());
      }
      if (events.isNotEmpty && mounted) setState(() {});
    } on Object catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      _consuming = false;
    }
  }

  void _submitLaunch(String puckId, double dx, double dy) {
    unawaited(
      _service
          .submitLaunch(
            roomId: _room.id,
            userId: widget.session.user.id,
            puckId: puckId,
            dx: dx,
            dy: dy,
          )
          .catchError((Object error) {
        if (mounted) setState(() => _error = error.toString());
      }),
    );
  }

  Future<void> _exit() async {
    try {
      if (_room.status == RoomStatus.active) {
        await _service.leaveRoom(_room.id);
      }
    } finally {
      widget.onExit();
    }
  }

  @override
  Widget build(BuildContext context) {
    final myTeam = _isHost ? Team.coral : Team.teal;
    final opponentTeam = _isHost ? Team.teal : Team.coral;
    final scores = _game.state.scores;
    final completed = _room.status == RoomStatus.finished ||
        _room.status == RoomStatus.cancelled;
    final won = completed && _room.winnerId == widget.session.user.id;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(Icons.bolt, color: Color(0xff4bd1a0), size: 13),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'CONNECTED · ROOM ${_room.code}',
                      style: const TextStyle(
                        color: Color(0xff769399),
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _exit,
                    child: const Text('EXIT'),
                  ),
                ],
              ),
              _ScoreRow(team: opponentTeam, score: scores[opponentTeam]!, label: 'OPPONENT'),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: fieldWidth / fieldHeight,
                    child: LayoutBuilder(
                      builder: (context, constraints) => ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onPanStart: (details) {
                                _dragStart = details.localPosition;
                                final pos = _transformTouchPosition(
                                  details.localPosition,
                                  constraints,
                                  _isHost,
                                );
                                _game.beginDrag(pos.dx, pos.dy);
                              },
                              onPanUpdate: (details) {
                                final start = _dragStart;
                                if (start == null) return;
                                final pos = _transformTouchPosition(
                                  details.localPosition,
                                  constraints,
                                  _isHost,
                                );
                                final startPos = _transformTouchPosition(
                                  start,
                                  constraints,
                                  _isHost,
                                );
                                _game.dragBy(
                                  pos.dx - startPos.dx,
                                  pos.dy - startPos.dy,
                                );
                              },
                              onPanEnd: (_) => _finishGesture(),
                              onPanCancel: _finishGesture,
                              child: Transform.rotate(
                                angle: _isHost ? 0 : 3.14159265359,
                                child: GameWidget(game: _game),
                              ),
                            ),
                            if (completed)
                              ColoredBox(
                                color: const Color(0xdd08191e),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text(
                                      'MATCH COMPLETE',
                                      style: TextStyle(
                                        color: Color(0xfff6c85f),
                                        letterSpacing: 2,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      won ? 'YOU WIN!' : 'OPPONENT WINS',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineMedium
                                          ?.copyWith(fontWeight: FontWeight.w900),
                                    ),
                                    const SizedBox(height: 22),
                                    FilledButton(
                                      onPressed: widget.onExit,
                                      child: const Text('BACK TO LOBBY'),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _ScoreRow(
                team: myTeam,
                score: scores[myTeam]!,
                label: 'YOU · ${myTeam.name.toUpperCase()}',
              ),
              const Text(
                'PULL BACK, AIM, AND RELEASE · FIRST TO 4',
                style: TextStyle(
                  color: Color(0xff718c91),
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              if (_error != null)
                Text(
                  _error!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xffff8c86),
                    fontSize: 10,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _finishGesture() {
    _dragStart = null;
    _game.finishDrag();
  }

  Offset _transformTouchPosition(
    Offset position,
    BoxConstraints constraints,
    bool isHost,
  ) {
    var x = position.dx / constraints.maxWidth * fieldWidth;
    var y = position.dy / constraints.maxHeight * fieldHeight;
    
    if (!isHost) {
      x = fieldWidth - x;
      y = fieldHeight - y;
    }
    
    return Offset(x, y);
  }
}

class _ScoreRow extends StatelessWidget {
  const _ScoreRow({
    required this.team,
    required this.score,
    required this.label,
  });

  final Team team;
  final int score;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        child: Row(
          children: [
            Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: team == Team.coral
                    ? const Color(0xffff5c56)
                    : const Color(0xff20c7b7),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.8,
                ),
              ),
            ),
            Text(
              '$score',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      );
}
