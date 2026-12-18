# Sling Puck Online

A Flutter + Flame 2D game for authenticated 1v1 online play on Android, iOS,
and web. An offline local demo is available without any backend credentials.

## Try immediately

```bash
flutter pub get
flutter run -d chrome
```

Choose **TRY OFFLINE DEMO** on the setup screen. Pull any puck backward and
release it; the first side to score four goals wins.

## Flutter

The project uses:

- Flutter stable 3.50+
- Dart 3.14+
- Flame for the 60 Hz game loop, rendering, and physics integration
- Supabase Auth, Postgres Row Level Security, Realtime, and Edge Functions

## Enable online play

1. Create a Supabase project.
2. Copy `env.example.json` to `env.json`.
3. Replace `SUPABASE_URL` and `SUPABASE_ANON_KEY`.
   These are public project identifiers. Never place a service-role key here.
4. Apply
   `supabase/migrations/20261218000000_sling_puck.sql` with the Supabase SQL
   editor or `supabase db push`.
5. Deploy the account-deletion Edge Function:

   ```bash
   supabase functions deploy delete-account
   ```

6. Configure `slingpuck://login-callback` and the deployed web origin as allowed
   Supabase Auth redirect URLs.
7. Enable email confirmation, CAPTCHA/rate limiting, a production SMTP sender,
   a 12-character password minimum, and leaked-password protection.
8. Run:

   ```bash
   flutter run --dart-define-from-file=env.json
   ```

## Online game model

- One authenticated account controls each side.
- Quick matchmaking and six-character private rooms are supported.
- The host simulates physics and publishes snapshots ten times per second.
- Shots are persisted as validated, rate-limited match events and replayed after
  reconnect.
- Supabase RLS limits reads/writes to room members.

This is a casual host-authoritative game, not tournament-grade anti-cheat. A
competitive release must move physics validation into a trusted server.

## Privacy and GDPR

Passwords and active sessions are never stored in app code. Native auth tokens
use `flutter_secure_storage`; Supabase manages password hashing. Users can
export their own data or permanently delete their account from the lobby.

The database collects only profile, consent timestamp, room participation,
latest match state, result, and the user's shot events. The public launch
operator must add their legal controller details, retention schedule, lawful
basis, processor list, and data-subject contact route.

## Checks

```bash
flutter analyze
flutter test
flutter build web
flutter build apk --release
```

The APK build requires an installed Android SDK, command-line tools, and JDK 17.
An iOS release must be built on macOS with Xcode.
