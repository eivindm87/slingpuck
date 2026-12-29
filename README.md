# Sling Puck Online

A Flutter + Flame 2D game for authenticated 1v1 online play on Android, iOS,
and web. An offline local demo is available without any backend credentials.

## Game status

The local two-player demo uses a center gate and five pucks per side. The
online game uses the same board and rotates the guest's view so each player
sees their own side at the bottom. Online play requires a configured Supabase
project and still needs end-to-end testing against a real backend.

The online mode is host-authoritative: server-side result checks do not prove
that a client simulated a match honestly. Do not treat it as a trusted
competitive or production-ready system.

## Try immediately

```bash
flutter pub get
flutter run -d chrome
```

Choose **TRY OFFLINE DEMO** on the setup screen for a local two-player game.
Each side starts with five pucks. Pull a puck toward your own end and release
it to send it through the center gate. The first player to clear every puck
from their side wins. Pucks belong to whichever side they are currently on;
there are no end goals. On a touchscreen, both players can shoot at once.
The bands are represented visually; pulls can start from anywhere on your side.
Puck impacts create short splashes, and the winner is celebrated with
fireworks. These animations are disabled when the device requests reduced
motion. The offline game is also available from the sign-in screen and lobby.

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
4. Apply all migrations in `supabase/migrations/` with the Supabase SQL editor or `supabase db push`:
   - `20261218000000_sling_puck.sql` — Base schema (rooms, auth, events)
   - `20261229000000_add_ratings.sql` — Player ratings and match results
   - `20261229000001_export_v2.sql` — Enhanced data export
   - `20261229000002_finalize_match.sql` — Original result finalization
   - `20261229000003_leaderboard.sql` — Leaderboard
   - `20261229000004_recovery.sql` — Recovery helpers
   - `20261229000005_sling_match.sql` — Slingpuck results and recovery fixes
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
- Guest shots are stored as rate-limited events for the host to process.
- Supabase RLS limits reads/writes to room members.
- The host publishes the final board before requesting an Elo update.

This is a casual host-authoritative game, not tournament-grade anti-cheat. A
competitive release must move physics validation into a trusted server.

## Privacy and GDPR

Passwords and active sessions are never stored in app code. Native auth tokens
use `flutter_secure_storage`; Supabase manages password hashing. Users can
request data export or account deletion from the lobby. These flows require
end-to-end testing and a privacy review before a public launch.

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
