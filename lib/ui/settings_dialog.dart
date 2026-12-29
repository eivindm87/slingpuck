import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SettingsDialog extends StatefulWidget {
  const SettingsDialog({
    required this.displayName,
    required this.email,
    super.key,
  });

  final String displayName;
  final String email;

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  late final TextEditingController _displayName;
  bool _busy = false;
  String? _error;
  String? _success;

  @override
  void initState() {
    super.initState();
    _displayName = TextEditingController(text: widget.displayName);
  }

  @override
  void dispose() {
    _displayName.dispose();
    super.dispose();
  }

  Future<void> _updateProfile() async {
    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });

    try {
      final newName = _displayName.text.trim();
      if (newName.length < 2 || newName.length > 30) {
        throw Exception('Display name must be 2-30 characters');
      }

      await Supabase.instance.client.auth.updateUser(
        UserAttributes(data: {'display_name': newName}),
      );

      setState(() {
        _success = 'Profile updated!';
      });

      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) Navigator.pop(context);
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: const Color(0xff0d2129),
    title: const Text('SETTINGS'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _displayName,
            enabled: !_busy,
            decoration: const InputDecoration(
              labelText: 'Display Name',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Email: ${widget.email}',
            style: const TextStyle(
              color: Color(0xff769399),
              fontSize: 12,
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _error!,
                style: const TextStyle(color: Color(0xffff8c86), fontSize: 12),
              ),
            ),
          if (_success != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _success!,
                style: const TextStyle(color: Color(0xff4bd1a0), fontSize: 12),
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context),
        child: const Text('CANCEL'),
      ),
      FilledButton(
        onPressed: _busy ? null : _updateProfile,
        child: Text(_busy ? 'SAVING...' : 'SAVE'),
      ),
    ],
  );
}
