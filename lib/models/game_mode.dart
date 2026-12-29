enum GameMode {
  classic,
  timed,
  arcade,
}

extension GameModeExt on GameMode {
  String get displayName {
    switch (this) {
      case GameMode.classic:
        return 'Classic';
      case GameMode.timed:
        return 'Timed (3 min)';
      case GameMode.arcade:
        return 'Arcade (No physics)';
    }
  }

  String get description {
    switch (this) {
      case GameMode.classic:
        return 'First to 4 goals wins';
      case GameMode.timed:
        return 'Most goals in 3 minutes';
      case GameMode.arcade:
        return 'Fast-paced, simplified physics';
    }
  }

  int get winningScore {
    switch (this) {
      case GameMode.classic:
        return 4;
      case GameMode.timed:
        return 999;
      case GameMode.arcade:
        return 5;
    }
  }

  int? get timeLimitSeconds {
    switch (this) {
      case GameMode.timed:
        return 180;
      default:
        return null;
    }
  }
}
