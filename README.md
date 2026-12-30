# Sling Puck Online

A Flutter + Flame 2D game for authenticated 1v1 online play on Android, iOS,
and web. An offline local demo is available without any backend credentials.

## Game status

The local two-player demo uses a center gate and five pucks per side. The
online game uses the same board and rotates the guest's view so each player
sees their own side at the bottom. The online match displays the signed-in
player's ID and their opponent's ID from the Supabase room. Online play
requires a configured Supabase project and still needs end-to-end testing
against a real backend.

The online mode is host-authoritative: server-side result checks do not prove
that a client simulated a match honestly. Do not treat it as a trusted
competitive or production-ready system.

## Try immediately

```bash
flutter pub get
flutter run -d chrome
```

Choose **TRY OFFLINE DEMO** on the setup screen for a local two-player game.
Each side starts with five pucks. Drag a puck back into your elastic band and
release it to send it through the center gate. Releasing before the puck reaches
the band leaves it where you placed it. The first player to clear every puck
from their side wins. Pucks turn to fire or ice when they cross into that side.
Players control all pucks on their own side; there are no end goals.
In the local lobby, choose **FIRE AT WILL** to shoot simultaneously or
**TURN BASED** to alternate shots. In turn-based play, a random side starts,
repositioning without shooting is free, and the next turn begins when all pucks
stop. The mode cannot be changed during a match; leave the match to return to
the lobby. Restarting starts a new match in the same mode. These modes are
currently available offline only.
Puck collisions create fire
or frost based on the striking puck, and the winner is celebrated with
fireworks. These animations are disabled when the device requests reduced
motion. The offline game is also available from the sign-in screen and lobby.
Its `userId1` and `userId2` labels are placeholders, not actual accounts.

The GitHub Pages deployment also builds a standalone browser demo at
`https://eivindm87.github.io/slingpuck/demo/`, opening directly into the local
lobby without login or backend configuration.

### Share an Android offline demo

Build a separate, signed demo APK with the Android release prerequisites and
signing setup below:

```powershell
flutter build apk --release --target=lib/offline_demo.dart
```

The output is `build/app/outputs/flutter-apk/app-release.apk`. It starts
directly in the local two-player game without a Supabase configuration or
login. It has a separate Android application ID and can coexist with the
online app. Share only the APK; never share the upload keystore or signing
configuration. Android may require recipients to allow installation from
their chosen file-sharing app. Only install APKs from a source you trust.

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

## Mobile release preparation

These steps prepare a build; they do not guarantee store acceptance. The
current app still needs real-device and end-to-end testing before submission.
Review the stores' current policies and SDK requirements again when releasing.

### Android

1. Install a current Android Studio, Android SDK command-line tools, Android
   SDK Platform 36 or newer, and the required build tools and NDK. Run
   `flutter doctor -v` and `flutter doctor --android-licenses` and resolve
   reported Android issues. Use a Java version supported by the installed
   Android Gradle Plugin and Gradle. If Flutter selects an older Android
   Studio JRE, use `flutter config --jdk-dir="C:\path\to\jdk"` to select a
   compatible JDK, then recheck `flutter doctor -v`.
2. Confirm that `com.slingpuck.sling_puck` is an application ID you control and
   can register in Play Console. Choose the final ID before publishing; it
   cannot be changed for updates to an existing Play listing.
3. Generate an upload keystore using Android Studio or the
   [Flutter signing guide](https://docs.flutter.dev/deployment/android#sign-the-app).
   Back up the keystore and its passwords securely. Never commit or share them.
4. Create `android/key.properties` locally with `storeFile`, `storePassword`,
   `keyAlias`, and `keyPassword`. On Windows, use an absolute keystore path
   with double backslashes, such as `C:\\private\\upload-keystore.jks`.
   This file and keystores are ignored by Git. Release builds require this
   configuration and do not fall back to the debug key.
5. Configure `env.json` for the intended production Supabase project. The URL
   and publishable key are embedded in the app and are not secrets. Never put
   a service-role key or other secret in the app or build defines.
6. Build a signed Android App Bundle:

   ```powershell
   flutter build appbundle --release --dart-define-from-file=env.json
   ```

   The output is `build/app/outputs/bundle/release/app.aab`. Verify the
   signature, target SDK, and app behavior on real devices, then upload it to
   a Play Console testing track. Google Play currently requires new apps to
   target at least API 36; this project sets a minimum target of 36.

### iOS

1. On a Mac, install the current Xcode and Flutter iOS prerequisites. Enroll in
   the Apple Developer Program and configure the signing team and a unique
   bundle ID you control in Xcode. The current ID is
   `com.slingpuck.slingPuck`; confirm it before creating the App Store listing.
2. Configure the production `env.json`, then build on macOS:

   ```bash
   flutter build ipa --release --dart-define-from-file=env.json
   ```

   Complete signing and upload through Xcode or Transporter, then test on
   iPhone and iPad using TestFlight. Apple publishes its current and upcoming
   [SDK requirements](https://developer.apple.com/app-store/submitting/).
   This Windows machine cannot build or sign an iOS archive.

### Before submitting either store

- Deploy and verify the backend, deletion function, production SMTP and mobile
  authentication redirects. Test sign-up, confirmation, sign-in, password
  recovery, two-player games, reconnection, results, export and account
  deletion using real test accounts on both platforms.
- Publish a complete, accurate privacy policy and support contact. Review the
  data collected by the app and its providers, then complete Google Play Data
  safety and Apple's App Privacy disclosures. Add an accessible privacy-policy
  link in the app and store listings.
- Provide a publicly accessible web path for requesting account and data
  deletion without reinstalling the app, as well as the existing in-app
  deletion option. The web build includes `delete-account.html`, which directs
  users to the browser-based deletion flow. Deploy it with the configured web
  app and test that page and the deletion function end to end before entering
  the page URL in Play Console. Explain any retained data accurately.
  See [Google Play's deletion requirements](https://support.google.com/googleplay/android-developer/answer/13327111)
  and [Apple's account-deletion guidance](https://developer.apple.com/help/app-review/guideline-reference/5-1-1-account-deletion/).
- Prepare accurate screenshots, descriptions, age/content ratings and reviewer
  access. Give reviewers working test accounts and any instructions needed to
  play an online match; keep the backend available during review.
- For applicable newer personal Play developer accounts, complete the
  [closed test](https://support.google.com/googleplay/android-developer/answer/14151465):
  at least 12 testers opted in continuously for 14 days before applying for
  production access.

## Checks

```bash
flutter analyze
flutter test
flutter build web
flutter build appbundle --release --dart-define-from-file=env.json
```

Mobile release builds additionally require the platform tools, credentials,
and signing setup described above.
