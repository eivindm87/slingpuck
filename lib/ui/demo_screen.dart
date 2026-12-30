import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sling_puck/game/puck_theme.dart';
import 'package:sling_puck/game/sling_board_game.dart';
import 'package:sling_puck/game/sling_board_physics.dart';
import 'package:sling_puck/game/sling_physics.dart';
import 'package:sling_puck/models/puck_state.dart';
import 'package:sling_puck/ui/match_result_overlay.dart';
import 'package:sling_puck/ui/player_label.dart';

class DemoScreen extends StatefulWidget {
  const DemoScreen({this.onExit, super.key});

  final VoidCallback? onExit;

  @override
  State<DemoScreen> createState() => _DemoScreenState();
}

class _DemoScreenState extends State<DemoScreen> {
  SlingBoardGame? _game;
  SlingPlayMode _mode = SlingPlayMode.fireAtWill;

  SlingBoardGame _newGame() => SlingBoardGame(
    mode: _mode,
    onChanged: () {
      if (mounted) setState(() {});
    },
  );

  void _reset() => setState(() => _game = _newGame());

  Future<void> _leaveMatch() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave this match?'),
        content: const Text('Your current match will end.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('LEAVE MATCH'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) setState(() => _game = null);
  }

  @override
  Widget build(BuildContext context) {
    final game = _game;
    if (game == null) return _buildLobby();
    game.effectsEnabled = !MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  TextButton(
                    onPressed: _leaveMatch,
                    child: const Text('LOBBY'),
                  ),
                  const Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'SLING PUCK · LOCAL TWO PLAYERS',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Restart',
                    onPressed: _reset,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              Text(
                _mode == SlingPlayMode.fireAtWill
                    ? 'FIRE AT WILL'
                    : 'TURN BASED',
                style: const TextStyle(
                  color: Color(0xffa6bbba),
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (_mode == SlingPlayMode.turnBased)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    game.waitingForPucks
                        ? 'WAIT FOR PUCKS TO STOP'
                        : game.currentTurn == Team.coral
                        ? "FIRE'S TURN"
                        : "ICE'S TURN",
                    style: TextStyle(
                      color: game.currentTurn == Team.coral
                          ? fireColor
                          : iceColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              PlayerLabel(
                label: 'ICE · TOP',
                playerId: 'userId2 (placeholder)',
                color: iceColor,
                count: pucksOnSide(game.state, Team.teal),
              ),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: fieldWidth / fieldHeight,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        Offset boardPosition(Offset localPosition) => Offset(
                          localPosition.dx / constraints.maxWidth * fieldWidth,
                          localPosition.dy /
                              constraints.maxHeight *
                              fieldHeight,
                        );

                        return ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Listener(
                                behavior: HitTestBehavior.opaque,
                                onPointerDown: (event) {
                                  final position = boardPosition(
                                    event.localPosition,
                                  );
                                  game.beginPull(
                                    event.pointer,
                                    position.dx,
                                    position.dy,
                                  );
                                },
                                onPointerMove: (event) {
                                  final position = boardPosition(
                                    event.localPosition,
                                  );
                                  game.movePull(
                                    event.pointer,
                                    position.dx,
                                    position.dy,
                                  );
                                },
                                onPointerUp: (event) =>
                                    game.endPull(event.pointer),
                                onPointerCancel: (event) =>
                                    game.endPull(event.pointer, cancel: true),
                                child: GameWidget(game: game),
                              ),
                              if (game.winner != null)
                                MatchResultOverlay(
                                  subtitle: 'ALL PUCKS CLEARED!',
                                  title: game.winner == Team.coral
                                      ? 'FIRE WINS!'
                                      : 'ICE WINS!',
                                  buttonLabel: 'PLAY AGAIN',
                                  onPressed: _reset,
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              PlayerLabel(
                label: 'FIRE · BOTTOM',
                playerId: 'userId1 (placeholder)',
                color: fireColor,
                count: pucksOnSide(game.state, Team.coral),
              ),
              const SizedBox(height: 6),
              const Text(
                'PULL THE PUCK INTO YOUR BAND AND RELEASE · CLEAR YOUR SIDE TO WIN',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xffa6bbba), fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLobby() => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: widget.onExit == null
                  ? const SizedBox(height: 48)
                  : TextButton(
                      onPressed: widget.onExit,
                      child: const Text('BACK'),
                    ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'LOCAL LOBBY',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text('CHOOSE YOUR GAME MODE'),
                        const SizedBox(height: 24),
                        SegmentedButton<SlingPlayMode>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: SlingPlayMode.fireAtWill,
                              label: Text('FIRE AT WILL'),
                            ),
                            ButtonSegment(
                              value: SlingPlayMode.turnBased,
                              label: Text('TURN BASED'),
                            ),
                          ],
                          selected: {_mode},
                          onSelectionChanged: (selection) =>
                              setState(() => _mode = selection.single),
                          style: SegmentedButton.styleFrom(
                            textStyle: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _mode == SlingPlayMode.fireAtWill
                              ? 'Both players can shoot at the same time.'
                              : 'Take turns shooting. A random player starts.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xffa6bbba)),
                        ),
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: _reset,
                          child: const Text('PLAY'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
