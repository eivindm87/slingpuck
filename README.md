# Sling Puck Online

A Flutter + Flame 2D game for authenticated 1v1 online play on Android, iOS,
and web. An offline local demo is available without any backend credentials.

## 🎮 Latest Updates

### Game Improvements
- **Fixed own-goal bug**: Pucks now only score for the opponent team, preventing self-scores
- **Board perspective**: Each player watches their own color from the bottom (like chess). The board rotates 180° for guest players
- **Smoother physics**: Added sub-stepped physics calculations (3 substeps) for more realistic ball movement and collision detection
- **Better collision handling**: Improved puck-to-puck interactions with more stable velocity resolution

### Competitive Features
- **Player ratings**: Elo-based rating system (starting at 1500) that updates after each match
- **Match statistics**: Track wins, losses, win rate, and skill brackets (Beginner → Master)
- **Rating brackets**: Automatic skill classification based on rating
- **Trusted match finalization**: Server-side verification of match results before rating updates
- **Player stats display**: View your rating, record, and rank in the lobby

### Data Privacy
- **Enhanced data export**: JSON-formatted export of your profile, ratings, and complete match history
- **GDPR compliance**: Full data portability with readable, structured output
- **Account deletion**: Secure deletion with cascade cleanup of all associated data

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
4. Apply all migrations in `supabase/migrations/` with the Supabase SQL editor or `supabase db push`:
   - `20261218000000_sling_puck.sql` — Base schema (rooms, auth, events)
   - `20261229000000_add_ratings.sql` — Player ratings and match results
   - `20261229000001_export_v2.sql` — Enhanced data export
   - `20261229000002_finalize_match.sql` — Elo-based rating finalization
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
- Match results are finalized server-side with Elo-based rating updates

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
