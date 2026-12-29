class PlayerStats {
  PlayerStats({
    required this.rating,
    required this.gamesPlayed,
    required this.wins,
  });

  final num rating;
  final int gamesPlayed;
  final int wins;

  int get losses => gamesPlayed - wins;
  double get winRate => gamesPlayed > 0 ? (wins / gamesPlayed * 100) : 0;

  String get ratingBracket {
    final r = rating.toInt();
    if (r < 1200) return 'Beginner';
    if (r < 1500) return 'Intermediate';
    if (r < 1800) return 'Advanced';
    if (r < 2100) return 'Expert';
    return 'Master';
  }
}
