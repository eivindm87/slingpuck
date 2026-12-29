import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sling_puck/game/sling_board_game.dart';
import 'package:sling_puck/game/sling_board_physics.dart';
import 'package:sling_puck/game/sling_physics.dart';
import 'package:sling_puck/models/puck_state.dart';

class DemoScreen extends StatefulWidget {
  const DemoScreen({required this.onExit, super.key});

  final VoidCallback onExit;

  @override
  State<DemoScreen> createState() => _DemoScreenState();
}

class _DemoScreenState extends State<DemoScreen> {
  late SlingBoardGame _game;

  @override
  void initState() {
    super.initState();
    _game = _newGame();
  }

  SlingBoardGame _newGame() => SlingBoardGame(
    onChanged: () {
      if (mounted) setState(() {});
    },
  );

  void _reset() => setState(() => _game = _newGame());

  @override
  Widget build(BuildContext context) {
    final game = _game;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  TextButton(
                    onPressed: widget.onExit,
                    child: const Text('BACK'),
                  ),
                  const Spacer(),
                  const Text(
                    'SLING PUCK · LOCAL TWO PLAYERS',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Restart',
                    onPressed: _reset,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              _SideCount(
                label: 'TEAL · TOP',
                color: const Color(0xff20c7b7),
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
                                ColoredBox(
                                  color: const Color(0xdd08191e),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Text(
                                        'ALL PUCKS CLEARED!',
                                        style: TextStyle(
                                          color: Color(0xfff6c85f),
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 2,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        game.winner == Team.coral
                                            ? 'CORAL WINS!'
                                            : 'TEAL WINS!',
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w900,
                                            ),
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
                        );
                      },
                    ),
                  ),
                ),
              ),
              _SideCount(
                label: 'CORAL · BOTTOM',
                color: const Color(0xffff5c56),
                count: pucksOnSide(game.state, Team.coral),
              ),
              const SizedBox(height: 6),
              const Text(
                'PULL TOWARD YOUR END, THEN RELEASE · CLEAR YOUR SIDE TO WIN',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xffa6bbba), fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SideCount extends StatelessWidget {
  const _SideCount({
    required this.label,
    required this.color,
    required this.count,
  });

  final String label;
  final Color color;
  final int count;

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
          '$count PUCKS',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
        ),
      ],
    ),
  );
}
