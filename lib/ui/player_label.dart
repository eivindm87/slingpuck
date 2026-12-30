import 'package:material_ui/material_ui.dart';

class PlayerLabel extends StatelessWidget {
  const PlayerLabel({
    required this.label,
    required this.playerId,
    required this.color,
    required this.count,
    super.key,
  });

  final String label;
  final String playerId;
  final Color color;
  final int count;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(Icons.circle, size: 12, color: color),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w900)),
            Text(
              playerId,
              style: const TextStyle(color: Color(0xffa6bbba), fontSize: 11),
            ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      Text('$count PUCKS'),
    ],
  );
}
