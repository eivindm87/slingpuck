import 'package:material_ui/material_ui.dart';
import 'package:sling_puck/models/player_stats.dart';

class PlayerStatsWidget extends StatelessWidget {
  const PlayerStatsWidget({
    required this.stats,
    this.compact = false,
    super.key,
  });

  final PlayerStats stats;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xff1a3d4a),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  stats.rating.toStringAsFixed(0),
                  style: const TextStyle(
                    color: Color(0xff4bd1a0),
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
                Text(
                  stats.ratingBracket.toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xff769399),
                    fontSize: 8,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${stats.wins}W - ${stats.losses}L',
                style: const TextStyle(
                  color: Color(0xfff6c85f),
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
              ),
              Text(
                '${stats.winRate.toStringAsFixed(1)}% WIN RATE',
                style: const TextStyle(
                  color: Color(0xff718c91),
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xff0d2129),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x335b8688), width: 1),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'YOUR RATING',
                    style: const TextStyle(
                      color: Color(0xff718c91),
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    ),
                  ),
                  Text(
                    stats.rating.toStringAsFixed(0),
                    style: const TextStyle(
                      color: Color(0xff4bd1a0),
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    stats.ratingBracket.toUpperCase(),
                    style: const TextStyle(
                      color: Color(0xfff6c85f),
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'RECORD',
                    style: const TextStyle(
                      color: Color(0xff718c91),
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    ),
                  ),
                  Text(
                    '${stats.wins}-${stats.losses}',
                    style: const TextStyle(
                      color: Color(0xfff6c85f),
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    '${stats.winRate.toStringAsFixed(1)}% WIN RATE',
                    style: const TextStyle(
                      color: Color(0xff4bd1a0),
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatBar(
                  label: 'GAMES PLAYED',
                  value: '${stats.gamesPlayed}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatBar extends StatelessWidget {
  const _StatBar({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          color: Color(0xff718c91),
          fontSize: 9,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        value,
        style: const TextStyle(
          color: Color(0xfff6c85f),
          fontSize: 14,
          fontWeight: FontWeight.w900,
        ),
      ),
    ],
  );
}
