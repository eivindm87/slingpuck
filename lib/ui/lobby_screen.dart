import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sling_puck/data/supabase_service.dart';
import 'package:sling_puck/models/match_room.dart';
import 'package:sling_puck/models/player_stats.dart';
import 'package:sling_puck/ui/demo_screen.dart';
import 'package:sling_puck/ui/leaderboard_widget.dart';
import 'package:sling_puck/ui/match_history_widget.dart';
import 'package:sling_puck/ui/player_stats_widget.dart';
import 'package:sling_puck/ui/settings_dialog.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({
    required this.session,
    required this.room,
    required this.onRoom,
    super.key,
  });

  final Session session;
  final MatchRoom? room;
  final ValueChanged<MatchRoom?> onRoom;

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  final _code = TextEditingController();
  late final SupabaseService _service =
      SupabaseService(Supabase.instance.client);
  RealtimeChannel? _channel;
  Timer? _fallbackPoll;
  bool _busy = false;
  String? _error;
  PlayerStats? _stats;
  List<LeaderboardEntry> _leaderboard = [];
  bool _loadingLeaderboard = false;
  List<MatchHistoryEntry> _matchHistory = [];
  bool _loadingHistory = false;

  @override
  void initState() {
    super.initState();
    _watchRoom(widget.room);
    _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final rating = await _service.getPlayerRating(widget.session.user.id);
      if (rating != null && mounted) {
        setState(() {
          _stats = PlayerStats(
            rating: rating.rating,
            gamesPlayed: rating.gamesPlayed,
            wins: rating.wins,
          );
        });
      }
    } on Object catch (_) {}
    _loadLeaderboard();
  }

  Future<void> _loadLeaderboard() async {
    if (!mounted) return;
    setState(() => _loadingLeaderboard = true);
    try {
      final entries = await _service.getLeaderboard(limit: 10);
      if (mounted) {
        setState(() {
          _leaderboard = entries;
        });
      }
    } on Object catch (_) {
    } finally {
      if (mounted) setState(() => _loadingLeaderboard = false);
    }
    _loadMatchHistory();
  }

  Future<void> _loadMatchHistory() async {
    if (!mounted) return;
    setState(() => _loadingHistory = true);
    try {
      final history = await _service.getMatchHistory(
        userId: widget.session.user.id,
        limit: 10,
      );
      if (mounted) {
        setState(() {
          _matchHistory = history;
        });
      }
    } on Object catch (_) {
    } finally {
      if (mounted) setState(() => _loadingHistory = false);
    }
  }

  @override
  void didUpdateWidget(covariant LobbyScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.room?.id != widget.room?.id) _watchRoom(widget.room);
  }

  @override
  void dispose() {
    _code.dispose();
    _fallbackPoll?.cancel();
    if (_channel != null) Supabase.instance.client.removeChannel(_channel!);
    super.dispose();
  }

  void _watchRoom(MatchRoom? room) {
    _fallbackPoll?.cancel();
    if (_channel != null) Supabase.instance.client.removeChannel(_channel!);
    _channel = null;
    if (room == null || room.status != RoomStatus.waiting) return;
    _channel = _service.watchRoom(
      room,
      onRoom: widget.onRoom,
      onEvent: () {},
    );
    _fallbackPoll = Timer.periodic(const Duration(seconds: 5), (_) async {
      try {
        final resumed = await _service.resumeRoom(widget.session.user.id);
        if (mounted) widget.onRoom(resumed);
      } on Object catch (error) {
        if (mounted) setState(() => _error = error.toString());
      }
    });
  }

  Future<void> _run(Future<MatchRoom> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      widget.onRoom(await action());
    } on Object catch (error) {
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelRoom() async {
    final room = widget.room;
    if (room == null) return;
    setState(() => _busy = true);
    try {
      await _service.leaveRoom(room.id);
      widget.onRoom(null);
    } on Object catch (error) {
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete account permanently?'),
        content: const Text(
          'Your profile, account, and match references will be removed. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await _service.deleteAccount();
    } on Object catch (error) {
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'SIGNED IN',
                          style: TextStyle(
                            color: Color(0xfff6c85f),
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                          ),
                        ),
                        Text(
                          widget.session.user.email ?? '',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Color(0xffd9e6e7)),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () {
                            showDialog<void>(
                              context: context,
                              builder: (context) => SettingsDialog(
                                displayName: widget.session.user.userMetadata?['display_name'] ?? 'Player',
                                email: widget.session.user.email ?? '',
                              ),
                            );
                          },
                    child: const Text('SETTINGS'),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => Supabase.instance.client.auth.signOut(),
                    child: const Text('SIGN OUT'),
                  ),
                ],
              ),
              if (_stats != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: PlayerStatsWidget(stats: _stats!, compact: true),
                ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 470),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _Puck(color: Color(0xff20c7b7)),
                                  SizedBox(width: 14),
                                  Text(
                                    'VS',
                                    style: TextStyle(
                                      color: Color(0xfff6c85f),
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  SizedBox(width: 14),
                                  _Puck(color: Color(0xffff5c56)),
                                ],
                              ),
                              const SizedBox(height: 15),
                              Text(
                                'ONLINE 1 VS 1',
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w900),
                              ),
                              const Padding(
                                padding: EdgeInsets.only(top: 8, bottom: 22),
                                child: Text(
                                  'Send every puck through the gate to clear your side.',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              if (room?.status == RoomStatus.waiting)
                                _WaitingRoom(
                                  room: room!,
                                  busy: _busy,
                                  onCancel: _cancelRoom,
                                )
                              else ...[
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                    onPressed: _busy ? null : () => _run(_service.quickMatch),
                                    child: const Text('QUICK MATCH'),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton(
                                    onPressed: _busy
                                        ? null
                                        : () => Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (context) => DemoScreen(
                                                onExit: () => Navigator.of(context).pop(),
                                              ),
                                            ),
                                          ),
                                    child: const Text('PLAY OFFLINE'),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                const Row(
                                  children: [
                                    Expanded(child: Divider()),
                                    Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 10),
                                      child: Text('OR PLAY A FRIEND'),
                                    ),
                                    Expanded(child: Divider()),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton(
                                    onPressed:
                                        _busy ? null : () => _run(_service.createRoom),
                                    child: const Text('CREATE PRIVATE ROOM'),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  controller: _code,
                                  maxLength: 6,
                                  textCapitalization: TextCapitalization.characters,
                                  textAlign: TextAlign.center,
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(
                                    labelText: '6-character room code',
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                    onPressed: _busy || _code.text.trim().length != 6
                                        ? null
                                        : () => _run(
                                              () => _service.joinRoom(_code.text),
                                            ),
                                    child: const Text('JOIN ROOM'),
                                  ),
                                ),
                              ],
                              if (_error != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 14),
                                  child: Text(
                                    _error!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xffff8c86),
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 20),
                              LeaderboardWidget(
                                entries: _leaderboard,
                                isLoading: _loadingLeaderboard,
                              ),
                              const SizedBox(height: 20),
                              MatchHistoryWidget(
                                entries: _matchHistory,
                                isLoading: _loadingHistory,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: _busy ? null : _service.exportAccountData,
                    child: const Text('Export my data'),
                  ),
                  const Text('•'),
                  TextButton(
                    onPressed: _busy ? null : _deleteAccount,
                    child: const Text('Delete account'),
                  ),
                ],
              ),
              const Text(
                'Match history is retained for online play. Account deletion '
                'removes it.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xff668187), fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Puck extends StatelessWidget {
  const _Puck({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24, width: 5),
        ),
      );
}

class _WaitingRoom extends StatelessWidget {
  const _WaitingRoom({
    required this.room,
    required this.busy,
    required this.onCancel,
  });

  final MatchRoom room;
  final bool busy;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const Text('ROOM CODE', style: TextStyle(letterSpacing: 2)),
          SelectableText(
            room.code,
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 7,
                ),
          ),
          const SizedBox(height: 14),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 10),
              Text('Waiting for opponent…'),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: busy ? null : onCancel,
              child: const Text('CANCEL ROOM'),
            ),
          ),
        ],
      );
}
