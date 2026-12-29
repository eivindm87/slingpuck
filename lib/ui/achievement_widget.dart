import 'package:material_ui/material_ui.dart';
import 'package:sling_puck/models/achievement.dart';

class AchievementBadge extends StatelessWidget {
  const AchievementBadge({
    required this.achievement,
    this.unlocked = true,
    super.key,
  });

  final Achievement achievement;
  final bool unlocked;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: achievement.displayName,
    child: Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: unlocked
            ? const Color(0xff1a3d4a)
            : const Color(0xff0a1a1f),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: unlocked
              ? const Color(0xff4bd1a0)
              : const Color(0x1a5b8688),
          width: 1.5,
        ),
      ),
      child: Center(
        child: Opacity(
          opacity: unlocked ? 1.0 : 0.3,
          child: Text(
            achievement.icon,
            style: const TextStyle(fontSize: 24),
          ),
        ),
      ),
    ),
  );
}

class AchievementShowcase extends StatelessWidget {
  const AchievementShowcase({
    required this.achievements,
    super.key,
  });

  final List<Achievement> achievements;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: const Color(0xff0d2129),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0x335b8688), width: 1),
    ),
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.emoji_events,
              color: Color(0xff4bd1a0),
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              'ACHIEVEMENTS (${achievements.length}/${Achievement.values.length})',
              style: const TextStyle(
                color: Color(0xfff6c85f),
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ...Achievement.values.map((ach) => AchievementBadge(
              achievement: ach,
              unlocked: achievements.contains(ach),
            )),
          ],
        ),
      ],
    ),
  );
}

class AchievementNotification extends StatelessWidget {
  const AchievementNotification({
    required this.achievement,
    super.key,
  });

  final Achievement achievement;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xff1a3d4a),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xff4bd1a0), width: 2),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          achievement.icon,
          style: const TextStyle(fontSize: 32),
        ),
        const SizedBox(height: 8),
        Text(
          'ACHIEVEMENT UNLOCKED',
          style: const TextStyle(
            color: Color(0xff4bd1a0),
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          achievement.displayName,
          style: const TextStyle(
            color: Color(0xfff6c85f),
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          achievement.description,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xff769399),
            fontSize: 11,
          ),
        ),
      ],
    ),
  );
}
