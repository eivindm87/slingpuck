import 'package:material_ui/material_ui.dart';

class LeaderboardEntry {
  LeaderboardEntry({
    required this.rank,
    required this.displayName,
    required this.rating,
    required this.gamesPlayed,
    required this.wins,
  });

  final int rank;
  final String displayName;
  final num rating;
  final int gamesPlayed;
  final int wins;

  double get winRate => gamesPlayed > 0 ? (wins / gamesPlayed * 100) : 0;
}

class LeaderboardWidget extends StatelessWidget {
  const LeaderboardWidget({
    required this.entries,
    this.isLoading = false,
    super.key,
  });

  final List<LeaderboardEntry> entries;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xff0d2129),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x335b8688), width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(
                  Icons.leaderboard,
                  color: Color(0xff4bd1a0),
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Text(
                  'TOP PLAYERS',
                  style: TextStyle(
                    color: Color(0xfff6c85f),
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
          if (isLoading)
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    const Color(0xff4bd1a0).withAlpha(200),
                  ),
                ),
              ),
            )
          else if (entries.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No rankings yet',
                style: TextStyle(color: Color(0xff769399)),
              ),
            )
          else
            Column(
              children: List.generate(
                entries.length,
                (index) => _LeaderboardRow(entry: entries[index]),
              ),
            ),
        ],
      ),
    );
  }
}

class _LeaderboardRow extends StatelessWidget {
  const _LeaderboardRow({required this.entry});

  final LeaderboardEntry entry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      border: Border(
        top: BorderSide(
          color: const Color(0x1a5b8688),
          width: 1,
        ),
      ),
    ),
    child: Row(
      children: [
        SizedBox(
          width: 32,
          child: Text(
            '#${entry.rank}',
            style: TextStyle(
              color: _rankColor(entry.rank),
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.displayName,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xffd9e6e7),
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
              ),
              Text(
                '${entry.wins}W - ${entry.gamesPlayed - entry.wins}L',
                style: const TextStyle(
                  color: Color(0xff769399),
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              entry.rating.toStringAsFixed(0),
              style: const TextStyle(
                color: Color(0xff4bd1a0),
                fontWeight: FontWeight.w900,
                fontSize: 14,
              ),
            ),
            Text(
              '${entry.winRate.toStringAsFixed(1)}%',
              style: const TextStyle(
                color: Color(0xfff6c85f),
                fontSize: 10,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Color _rankColor(int rank) {
    if (rank == 1) return const Color(0xffffd700);
    if (rank == 2) return const Color(0xffc0c0c0);
    if (rank == 3) return const Color(0xffcd7f32);
    return const Color(0xff4bd1a0);
  }
}
