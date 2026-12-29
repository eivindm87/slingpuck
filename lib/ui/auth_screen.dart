import 'package:material_ui/material_ui.dart';
import 'package:sling_puck/core/app_config.dart';
import 'package:sling_puck/ui/demo_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.recoveryMode = false});

  final bool recoveryMode;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

enum _AuthMode { signIn, signUp, reset }

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _displayName = TextEditingController();
  _AuthMode _mode = _AuthMode.signIn;
  bool _privacyAccepted = false;
  bool _busy = false;
  String? _error;
  String? _message;

  SupabaseClient get _client => Supabase.instance.client;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _displayName.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      if (widget.recoveryMode) {
        if (_password.text.length < 12) {
          throw const FormatException('Use at least 12 characters.');
        }
        await _client.auth.updateUser(
          UserAttributes(password: _password.text),
        );
        await _client.auth.signOut();
        return;
      }

      if (_mode == _AuthMode.reset) {
        await _client.auth.resetPasswordForEmail(
          _email.text.trim(),
          redirectTo: AppConfig.authRedirectUrl,
        );
        setState(() => _message = 'Check your email for the reset link.');
      } else if (_mode == _AuthMode.signUp) {
        if (!_privacyAccepted) {
          throw const FormatException('Accept the privacy notice first.');
        }
        if (_password.text.length < 12) {
          throw const FormatException('Use at least 12 characters.');
        }
        await _client.auth.signUp(
          email: _email.text.trim(),
          password: _password.text,
          emailRedirectTo: AppConfig.authRedirectUrl,
          data: {
            'display_name': _displayName.text.trim().isEmpty
                ? 'Player'
                : _displayName.text.trim(),
            'privacy_accepted_at': DateTime.now().toUtc().toIso8601String(),
          },
        );
        setState(() => _message = 'Check your email to confirm the account.');
      } else {
        await _client.auth.signInWithPassword(
          email: _email.text.trim(),
          password: _password.text,
        );
      }
    } on AuthException catch (error) {
      setState(() => _error = error.message);
    } on Object catch (error) {
      setState(() => _error = error.toString().replaceFirst('FormatException: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.recoveryMode
        ? 'Choose a new password'
        : switch (_mode) {
            _AuthMode.signIn => 'Sign in to challenge a player',
            _AuthMode.signUp => 'Create your player account',
            _AuthMode.reset => 'Reset your password',
          };
    return Scaffold(
      backgroundColor: const Color(0xff10262f),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 470),
              child: Column(
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _BrandPuck(color: Color(0xff20c7b7)),
                      SizedBox(width: 8),
                      _BrandPuck(color: Color(0xffff5c56)),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'ONLINE 1 VS 1',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: const Color(0xfff6c85f),
                          fontWeight: FontWeight.w900,
                          letterSpacing: 3,
                        ),
                  ),
                  Text(
                    'SLING PUCK',
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2,
                        ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 26),
                    child: Text(title, style: const TextStyle(color: Color(0xff9cb7bb))),
                  ),
                  if (!widget.recoveryMode) ...[
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (!widget.recoveryMode && _mode == _AuthMode.signUp) ...[
                    TextField(
                      controller: _displayName,
                      autofillHints: const [AutofillHints.nickname],
                      maxLength: 30,
                      decoration: const InputDecoration(
                        labelText: 'Display name',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (widget.recoveryMode || _mode != _AuthMode.reset) ...[
                    TextField(
                      controller: _password,
                      obscureText: true,
                      autofillHints: [
                        _mode == _AuthMode.signUp
                            ? AutofillHints.newPassword
                            : AutofillHints.password,
                      ],
                      decoration: InputDecoration(
                        labelText: widget.recoveryMode
                            ? 'New password (12+ characters)'
                            : 'Password',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (!widget.recoveryMode && _mode == _AuthMode.signUp)
                    CheckboxListTile(
                      value: _privacyAccepted,
                      onChanged: (value) =>
                          setState(() => _privacyAccepted = value ?? false),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'I accept the privacy notice. My profile and match history '
                        'are stored for online play; I can export or delete them.',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xffff8c86)),
                      ),
                    ),
                  if (_message != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        _message!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xff61ddcc)),
                      ),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy ? null : _submit,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        backgroundColor: const Color(0xfff6c85f),
                        foregroundColor: const Color(0xff13262c),
                      ),
                      child: _busy
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_buttonLabel),
                    ),
                  ),
                  if (!widget.recoveryMode) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 18,
                      children: [
                        if (_mode == _AuthMode.signIn)
                          TextButton(
                            onPressed: () => setState(() => _mode = _AuthMode.signUp),
                            child: const Text('Create account'),
                          ),
                        if (_mode == _AuthMode.signIn)
                          TextButton(
                            onPressed: () => setState(() => _mode = _AuthMode.reset),
                            child: const Text('Forgot password?'),
                          ),
                        if (_mode != _AuthMode.signIn)
                          TextButton(
                            onPressed: () => setState(() => _mode = _AuthMode.signIn),
                            child: const Text('Back to sign in'),
                          ),
                        TextButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (context) => DemoScreen(
                                onExit: () => Navigator.of(context).pop(),
                              ),
                            ),
                          ),
                          child: const Text('Play offline'),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 24),
                  const Text(
                    'Passwords are handled by Supabase Auth and never stored by '
                    'the game client.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xff668187), fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String get _buttonLabel {
    if (widget.recoveryMode) return 'UPDATE PASSWORD';
    return switch (_mode) {
      _AuthMode.signIn => 'SIGN IN',
      _AuthMode.signUp => 'CREATE ACCOUNT',
      _AuthMode.reset => 'SEND RESET EMAIL',
    };
  }
}

class _BrandPuck extends StatelessWidget {
  const _BrandPuck({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24, width: 4),
        ),
      );
}
