import 'package:flutter/material.dart';
import 'package:sling_puck/models/player_stats.dart';

class MatchHistoryEntry {
  MatchHistoryEntry({
    required this.matchId,
    required this.opponentName,
    required this.won,
    required this.ratingBefore,
    required this.ratingAfter,
    required this.duration,
    required this.completedAt,
  });

  final String matchId;
  final String opponentName;
  final bool won;
  final num? ratingBefore;
  final num? ratingAfter;
  final int duration;
  final DateTime completedAt;

  int get ratingChange {
    if (ratingBefore == null || ratingAfter == null) return 0;
    return (ratingAfter! - ratingBefore!).toInt();
  }

  String get durationStr {
    final minutes = duration ~/ 60;
    final seconds = duration % 60;
    return '${minutes}m ${seconds}s';
  }
}

class MatchHistoryWidget extends StatelessWidget {
  const MatchHistoryWidget({
    required this.entries,
    this.isLoading = false,
    super.key,
  });

  final List<MatchHistoryEntry> entries;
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
                  Icons.history,
                  color: Color(0xff4bd1a0),
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Text(
                  'RECENT MATCHES',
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
                'No matches yet',
                style: TextStyle(color: Color(0xff769399)),
              ),
            )
          else
            Column(
              children: List.generate(
                entries.length,
                (index) => _MatchRow(entry: entries[index]),
              ),
            ),
        ],
      ),
    );
  }
}

class _MatchRow extends StatelessWidget {
  const _MatchRow({required this.entry});

  final MatchHistoryEntry entry;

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
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: entry.won
                ? const Color(0xff4bd1a0).withAlpha(51)
                : const Color(0xffff8c86).withAlpha(51),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Text(
              entry.won ? 'W' : 'L',
              style: TextStyle(
                color: entry.won
                    ? const Color(0xff4bd1a0)
                    : const Color(0xffff8c86),
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.opponentName,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xffd9e6e7),
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
              ),
              Row(
                children: [
                  Text(
                    entry.durationStr,
                    style: const TextStyle(
                      color: Color(0xff769399),
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatTime(entry.completedAt),
                    style: const TextStyle(
                      color: Color(0xff769399),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (entry.ratingBefore != null && entry.ratingAfter != null) ...[
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                entry.ratingBefore!.toStringAsFixed(0),
                style: const TextStyle(
                  color: Color(0xff769399),
                  fontWeight: FontWeight.w900,
                  fontSize: 11,
                ),
              ),
              Text(
                entry.ratingChange > 0
                    ? '+${entry.ratingChange}'
                    : '${entry.ratingChange}',
                style: TextStyle(
                  color: entry.ratingChange > 0
                      ? const Color(0xff4bd1a0)
                      : const Color(0xffff8c86),
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);

    if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours}h ago';
    } else if (diff.inDays < 7) {
      return '${diff.inDays}d ago';
    } else {
      return 'long ago';
    }
  }
}
