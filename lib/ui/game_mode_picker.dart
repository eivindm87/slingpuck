import 'package:material_ui/material_ui.dart';
import 'package:sling_puck/models/game_mode.dart';

class GameModePicker extends StatefulWidget {
  const GameModePicker({
    required this.onModeSelected,
    this.initialMode = GameMode.classic,
    super.key,
  });

  final ValueChanged<GameMode> onModeSelected;
  final GameMode initialMode;

  @override
  State<GameModePicker> createState() => _GameModePickerState();
}

class _GameModePickerState extends State<GameModePicker> {
  late GameMode _selectedMode;

  @override
  void initState() {
    super.initState();
    _selectedMode = widget.initialMode;
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Text(
              'SELECT GAME MODE',
              style: TextStyle(
                color: Color(0xfff6c85f),
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 24),
            ...GameMode.values.map((mode) => _ModeCard(
              mode: mode,
              isSelected: _selectedMode == mode,
              onTap: () => setState(() => _selectedMode = mode),
            )),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  widget.onModeSelected(_selectedMode);
                  Navigator.pop(context);
                },
                child: const Text('PLAY'),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.mode,
    required this.isSelected,
    required this.onTap,
  });

  final GameMode mode;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isSelected
            ? const Color(0xff1a3d4a)
            : const Color(0xff0d2129),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected
              ? const Color(0xff4bd1a0)
              : const Color(0x335b8688),
          width: 2,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected
                    ? const Color(0xff4bd1a0)
                    : const Color(0xff769399),
                width: 2,
              ),
            ),
            child: isSelected
                ? const Icon(
                    Icons.check,
                    size: 12,
                    color: Color(0xff4bd1a0),
                  )
                : null,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mode.displayName.toUpperCase(),
                  style: TextStyle(
                    color: isSelected
                        ? const Color(0xff4bd1a0)
                        : const Color(0xffd9e6e7),
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
                Text(
                  mode.description,
                  style: const TextStyle(
                    color: Color(0xff769399),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
