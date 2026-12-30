import 'dart:async';
import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sling_puck/data/supabase_service.dart';
import 'package:sling_puck/game/puck_theme.dart';
import 'package:sling_puck/game/sling_board_game.dart';
import 'package:sling_puck/game/sling_board_physics.dart';
import 'package:sling_puck/game/sling_physics.dart';
import 'package:sling_puck/models/match_room.dart';
import 'package:sling_puck/models/puck_state.dart';
import 'package:sling_puck/ui/match_result_overlay.dart';
import 'package:sling_puck/ui/player_label.dart';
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
  late final SlingBoardGame _game;
  RealtimeChannel? _channel;
  Timer? _publishTimer;
  Timer? _eventTimer;
  Timer? _roomTimer;
  bool _publishing = false;
  bool _consuming = false;
  bool _refreshing = false;
  DateTime? _retryAfter;
  String? _error;

  bool get _isHost => _room.hostId == widget.session.user.id;
  bool get _completed =>
      _room.status == RoomStatus.finished ||
      _room.status == RoomStatus.cancelled;

  @override
  void initState() {
    super.initState();
    _room = widget.room;
    _service = SupabaseService(Supabase.instance.client);
    final initialState = _room.state.version == 0
        ? initialSlingState()
        : _room.state.copy();
    _game = SlingBoardGame(
      initialState: initialState,
      isHost: _isHost,
      localSide: _isHost ? Team.coral : Team.teal,
      onLaunch: _submitLaunch,
      onChanged: () {
        if (mounted) setState(() {});
      },
    );
    _channel = _service.watchRoom(
      _room,
      onRoom: _onRoom,
      onEvent: _consumeEvents,
    );
    _roomTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _refreshRoom(),
    );
    if (_isHost) {
      _publishTimer = Timer.periodic(
        const Duration(milliseconds: 100),
        (_) => _publish(),
      );
      _eventTimer = Timer.periodic(
        const Duration(milliseconds: 350),
        (_) => _consumeEvents(),
      );
      _consumeEvents();
    }
  }

  @override
  void dispose() {
    _publishTimer?.cancel();
    _eventTimer?.cancel();
    _roomTimer?.cancel();
    if (_channel != null) Supabase.instance.client.removeChannel(_channel!);
    super.dispose();
  }

  void _onRoom(MatchRoom next) {
    if (!mounted || next.id != _room.id) return;
    if (_completed && next.status == RoomStatus.active) return;
    if (!_isHost && next.state.version > 0) {
      _game.applyNetworkState(next.state);
    }
    setState(() => _room = next);
    widget.onRoom(next);
  }

  Future<void> _refreshRoom() async {
    if (_refreshing || _completed) return;
    _refreshing = true;
    try {
      _onRoom(await _service.getRoom(_room.id));
    } on Object catch (error) {
      if (mounted) setState(() => _error = 'Connection: $error');
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _publish() async {
    if (_publishing || !_isHost || _room.status != RoomStatus.active) return;
    if (_retryAfter != null && DateTime.now().isBefore(_retryAfter!)) return;
    _publishing = true;
    try {
      await _service.publishState(_room.id, _game.state.copy());
      final winner = _game.winner;
      if (winner != null) {
        final winnerId = winner == Team.coral ? _room.hostId : _room.guestId;
        if (winnerId == null) throw StateError('The opponent has not joined.');
        await _service.finalizeMatch(_room.id, winnerId);
        await _refreshRoom();
      }
      _retryAfter = null;
      if (mounted && _error != null) setState(() => _error = null);
    } on Object catch (error) {
      _retryAfter = DateTime.now().add(const Duration(seconds: 2));
      if (mounted) setState(() => _error = 'Could not sync match: $error');
    } finally {
      _publishing = false;
    }
  }

  Future<void> _consumeEvents() async {
    if (!_isHost || _room.guestId == null || _consuming || _completed) return;
    _consuming = true;
    try {
      final events = await _service.consumeGuestLaunches(
        _room.id,
        _room.guestId!,
      );
      for (final event in events) {
        final payload = Map<String, dynamic>.from(event['payload'] as Map);
        final puckId = payload['puck_id'];
        final x = (payload['x'] as num?)?.toDouble();
        final y = (payload['y'] as num?)?.toDouble();
        final dx = (payload['dx'] as num?)?.toDouble();
        final dy = (payload['dy'] as num?)?.toDouble();
        if (puckId is String && dx != null && dy != null) {
          _game.applyRemoteLaunch(puckId, dx, dy, Team.teal, x: x, y: y);
        }
        await _service.markEventProcessed((event['id'] as num).toInt());
      }
    } on Object catch (error) {
      if (mounted) setState(() => _error = 'Could not receive shots: $error');
    } finally {
      _consuming = false;
    }
  }

  void _submitLaunch(String puckId, double x, double y, double dx, double dy) {
    unawaited(
      _service
          .submitLaunch(
            roomId: _room.id,
            userId: widget.session.user.id,
            puckId: puckId,
            x: x,
            y: y,
            dx: dx,
            dy: dy,
          )
          .catchError((Object error) {
            if (mounted) setState(() => _error = 'Could not send shot: $error');
          }),
    );
  }

  Future<void> _exit() async {
    try {
      if (_room.status == RoomStatus.active) await _service.leaveRoom(_room.id);
      widget.onExit();
    } on Object catch (error) {
      if (mounted) setState(() => _error = 'Could not leave match: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    _game.effectsEnabled = !MediaQuery.disableAnimationsOf(context);
    final myTeam = _isHost ? Team.coral : Team.teal;
    final opponentTeam = _isHost ? Team.teal : Team.coral;
    final won = _room.winnerId == widget.session.user.id;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: Text('ROOM ${_room.code}')),
                  TextButton(onPressed: _exit, child: const Text('EXIT')),
                ],
              ),
              MatchPlayerLabel(
                room: _room,
                currentUserId: widget.session.user.id,
                isOpponent: true,
                team: opponentTeam,
                count: pucksOnSide(_game.state, opponentTeam),
              ),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: fieldWidth / fieldHeight,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        Offset position(Offset local) {
                          final point = slingBoardPosition(
                            local.dx / constraints.maxWidth * fieldWidth,
                            local.dy / constraints.maxHeight * fieldHeight,
                            rotated: !_isHost,
                          );
                          return Offset(point.x, point.y);
                        }

                        return ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Listener(
                                behavior: HitTestBehavior.opaque,
                                onPointerDown: (event) {
                                  if (_completed) return;
                                  final p = position(event.localPosition);
                                  _game.beginPull(event.pointer, p.dx, p.dy);
                                },
                                onPointerMove: (event) {
                                  final p = position(event.localPosition);
                                  _game.movePull(event.pointer, p.dx, p.dy);
                                },
                                onPointerUp: (event) =>
                                    _game.endPull(event.pointer),
                                onPointerCancel: (event) =>
                                    _game.endPull(event.pointer, cancel: true),
                                child: Transform.rotate(
                                  angle: _isHost ? 0 : math.pi,
                                  child: GameWidget(game: _game),
                                ),
                              ),
                              if (_completed)
                                MatchResultOverlay(
                                  title: _room.winnerId == null
                                      ? 'MATCH ENDED'
                                      : won
                                      ? 'YOU WIN!'
                                      : 'OPPONENT WINS',
                                  celebrate: _room.winnerId != null,
                                  buttonLabel: 'BACK TO LOBBY',
                                  onPressed: widget.onExit,
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              MatchPlayerLabel(
                room: _room,
                currentUserId: widget.session.user.id,
                isOpponent: false,
                team: myTeam,
                count: pucksOnSide(_game.state, myTeam),
              ),
              const Text(
                'PULL THE PUCK INTO YOUR BAND AND RELEASE · CLEAR YOUR SIDE TO WIN',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xffa6bbba), fontSize: 10),
              ),
              if (_game.winner != null && !_completed)
                const Text('Saving result...'),
              if (_error != null)
                Text(_error!, style: const TextStyle(color: Color(0xffff8c86))),
            ],
          ),
        ),
      ),
    );
  }
}

class MatchPlayerLabel extends StatelessWidget {
  const MatchPlayerLabel({
    required this.room,
    required this.currentUserId,
    required this.isOpponent,
    required this.team,
    required this.count,
    super.key,
  });

  final MatchRoom room;
  final String currentUserId;
  final bool isOpponent;
  final Team team;
  final int count;

  @override
  Widget build(BuildContext context) {
    final opponentId = room.opponentIdFor(currentUserId);
    final playerId = isOpponent ? opponentId : currentUserId;
    return PlayerLabel(
      label: '${isOpponent ? 'OPPONENT' : 'YOU'} · ${puckElementName(team)}',
      playerId: playerId ?? 'Waiting for opponent',
      color: puckColor(team),
      count: count,
    );
  }
}
