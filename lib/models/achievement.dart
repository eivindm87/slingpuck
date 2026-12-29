enum Achievement {
  firstWin,
  tenWins,
  fiftyWins,
  hundredWins,
  winStreak3,
  winStreak5,
  masterRank,
  perfectGame,
  comebackWin,
}

extension AchievementExt on Achievement {
  String get id {
    switch (this) {
      case Achievement.firstWin:
        return 'first_win';
      case Achievement.tenWins:
        return 'ten_wins';
      case Achievement.fiftyWins:
        return 'fifty_wins';
      case Achievement.hundredWins:
        return 'hundred_wins';
      case Achievement.winStreak3:
        return 'win_streak_3';
      case Achievement.winStreak5:
        return 'win_streak_5';
      case Achievement.masterRank:
        return 'master_rank';
      case Achievement.perfectGame:
        return 'perfect_game';
      case Achievement.comebackWin:
        return 'comeback_win';
    }
  }

  String get displayName {
    switch (this) {
      case Achievement.firstWin:
        return 'First Blood';
      case Achievement.tenWins:
        return 'Winning Streak';
      case Achievement.fiftyWins:
        return 'Competitor';
      case Achievement.hundredWins:
        return 'Legend';
      case Achievement.winStreak3:
        return 'On Fire';
      case Achievement.winStreak5:
        return 'Unstoppable';
      case Achievement.masterRank:
        return 'Master Tactician';
      case Achievement.perfectGame:
        return 'Flawless Victory';
      case Achievement.comebackWin:
        return 'Never Give Up';
    }
  }

  String get description {
    switch (this) {
      case Achievement.firstWin:
        return 'Win your first match';
      case Achievement.tenWins:
        return 'Accumulate 10 wins';
      case Achievement.fiftyWins:
        return 'Accumulate 50 wins';
      case Achievement.hundredWins:
        return 'Accumulate 100 wins';
      case Achievement.winStreak3:
        return 'Win 3 matches in a row';
      case Achievement.winStreak5:
        return 'Win 5 matches in a row';
      case Achievement.masterRank:
        return 'Reach Master rank (2100+ rating)';
      case Achievement.perfectGame:
        return 'Win without conceding a goal';
      case Achievement.comebackWin:
        return 'Win after being down 3-0';
    }
  }

  String get icon {
    switch (this) {
      case Achievement.firstWin:
        return '🏆';
      case Achievement.tenWins:
        return '⭐';
      case Achievement.fiftyWins:
        return '🌟';
      case Achievement.hundredWins:
        return '✨';
      case Achievement.winStreak3:
        return '🔥';
      case Achievement.winStreak5:
        return '🌪️';
      case Achievement.masterRank:
        return '👑';
      case Achievement.perfectGame:
        return '💎';
      case Achievement.comebackWin:
        return '🚀';
    }
  }
}
