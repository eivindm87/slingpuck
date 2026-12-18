import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sling_puck/game/sling_physics.dart';
import 'package:sling_puck/game/sling_puck_game.dart';
import 'package:sling_puck/models/puck_state.dart';

class DemoScreen extends StatefulWidget {
  const DemoScreen({required this.onExit, super.key});

  final VoidCallback onExit;

  @override
  State<DemoScreen> createState() => _DemoScreenState();
}

class _DemoScreenState extends State<DemoScreen> {
  SlingPuckGame? _game;
  Offset? _dragStart;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    _game = SlingPuckGame(
      initialState: MatchState.initial(),
      isHost: true,
      localSeat: 0,
      allowBothSeats: true,
      onLaunch: (_, _, _) {},
      onStateChanged: (_) {
        if (mounted) setState(() {});
      },
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final game = _game!;
    final scores = game.state.scores;
    final coralWon = scores[Team.coral]! >= winningScore;
    final tealWon = scores[Team.teal]! >= winningScore;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  TextButton(onPressed: widget.onExit, child: const Text('BACK')),
                  const Spacer(),
                  const Text(
                    'OFFLINE DEMO · TWO SIDES',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Restart',
                    onPressed: _reset,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              _DemoScore(
                label: 'TEAL',
                color: const Color(0xff20c7b7),
                score: scores[Team.teal]!,
              ),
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
                                game.beginDrag(
                                  details.localPosition.dx /
                                      constraints.maxWidth *
                                      fieldWidth,
                                  details.localPosition.dy /
                                      constraints.maxHeight *
                                      fieldHeight,
                                );
                              },
                              onPanUpdate: (details) {
                                final start = _dragStart;
                                if (start == null) return;
                                game.dragBy(
                                  (details.localPosition.dx - start.dx) /
                                      constraints.maxWidth *
                                      fieldWidth,
                                  (details.localPosition.dy - start.dy) /
                                      constraints.maxHeight *
                                      fieldHeight,
                                );
                              },
                              onPanEnd: (_) => _finishDrag(game),
                              onPanCancel: () => _finishDrag(game),
                              child: GameWidget(game: game),
                            ),
                            if (coralWon || tealWon)
                              ColoredBox(
                                color: const Color(0xdd08191e),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text(
                                      'MATCH COMPLETE',
                                      style: TextStyle(
                                        color: Color(0xfff6c85f),
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 2,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      coralWon ? 'CORAL WINS!' : 'TEAL WINS!',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineMedium
                                          ?.copyWith(fontWeight: FontWeight.w900),
                                    ),
                                    const SizedBox(height: 20),
                                    FilledButton(
                                      onPressed: _reset,
                                      child: const Text('PLAY AGAIN'),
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
              _DemoScore(
                label: 'CORAL',
                color: const Color(0xffff5c56),
                score: scores[Team.coral]!,
              ),
              const SizedBox(height: 6),
              const Text(
                'Pull either side backward, then release',
                style: TextStyle(color: Color(0xff718c91), fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _finishDrag(SlingPuckGame game) {
    _dragStart = null;
    game.finishDrag();
  }
}

class _DemoScore extends StatelessWidget {
  const _DemoScore({
    required this.label,
    required this.color,
    required this.score,
  });

  final String label;
  final Color color;
  final int score;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        child: Row(
          children: [
            Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.8,
                ),
              ),
            ),
            Text(
              '$score',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
          ],
        ),
      );
}
