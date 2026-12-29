# Development Guide

## Project Structure

```
lib/
├── core/
│   └── app_config.dart              # Environment config (Supabase URLs)
├── data/
│   ├── secure_auth_storage.dart     # Secure token storage
│   └── supabase_service.dart        # All backend API calls
├── game/
│   ├── sling_puck_game.dart         # Flame game loop
│   └── sling_physics.dart           # Physics simulation & scoring
├── models/
│   ├── achievement.dart             # Achievement definitions
│   ├── game_mode.dart               # Game mode types
│   ├── match_room.dart              # Room state model
│   └── puck_state.dart              # Ball/puck physics state
├── ui/
│   ├── achievement_widget.dart      # Badge displays
│   ├── auth_screen.dart             # Login/signup
│   ├── demo_screen.dart             # Offline demo
│   ├── game_mode_picker.dart        # Mode selection
│   ├── game_screen.dart             # Main game UI
│   ├── leaderboard_widget.dart      # Top 50 players
│   ├── lobby_screen.dart            # Main menu
│   ├── match_history_widget.dart    # Recent matches
│   ├── network_indicator.dart       # Connection status
│   ├── player_stats_widget.dart     # Rating display
│   └── settings_dialog.dart         # Profile editing
└── main.dart                        # App entry point

supabase/
├── functions/
│   └── delete-account/              # Edge function for GDPR deletion
└── migrations/
    ├── 20261218000000_sling_puck.sql        # Base schema
    ├── 20261229000000_add_ratings.sql       # Player ratings
    ├── 20261229000001_export_v2.sql         # Data export
    ├── 20261229000002_finalize_match.sql    # Rating calculations
    ├── 20261229000003_leaderboard.sql       # Leaderboard query
    └── 20261229000004_recovery.sql          # Reconnection helpers
```

## Development Setup

### Prerequisites
- Flutter 3.50+ with stable channel
- Dart 3.14+
- Supabase CLI (for running migrations locally)
- An IDE (VS Code with Flutter/Dart extensions recommended)

### Local Development

1. **Clone and setup:**
```bash
git clone https://github.com/eivindm87/slingpuck.git
cd slingpuck
flutter pub get
```

2. **Configure environment:**
```bash
cp env.example.json env.json
# Edit env.json with your Supabase credentials
```

3. **Run offline demo:**
```bash
flutter run -d chrome
# Select "TRY OFFLINE DEMO" - no backend needed
```

4. **Run against Supabase:**
```bash
# First time: apply all migrations to your Supabase project
supabase db push
supabase functions deploy delete-account

# Then run with Supabase:
flutter run --dart-define-from-file=env.json -d chrome
```

## Key Files to Understand

### Physics Engine (`lib/game/sling_physics.dart`)
- Handles all ball movement and collisions
- Uses sub-stepped integration (3 substeps per frame) for smooth motion
- Friction, restitution, and velocity limits
- **Own-goal fix**: Team validation on goal scoring (puck.team must differ from scoring team)
- Collision detection and impulse-based response

### Game State (`lib/models/puck_state.dart`)
- `PuckState`: Individual ball with position, velocity, team, and radius
- `MatchState`: All pucks + scores + version number
- Serializable to/from JSON for network sync

### Network Sync (`lib/ui/game_screen.dart`)
- Host publishes state 10x per second
- Guest receives snapshots via Realtime subscription
- Shot events are persisted and replayed
- Rate limited to prevent griefing (12 shots per 5 seconds)

### Ratings (`lib/data/supabase_service.dart`)
- Calls `finalize_match()` server-side after winner determined
- Elo formula with K=32
- Server calculates and updates rating atomically
- Match history retrievable with `getMatchHistory()`

## Common Development Tasks

### Add a New Game Mode

1. Update `GameMode` enum in `lib/models/game_mode.dart`
2. Add display name, description, winning score
3. Update game logic in `lib/game/sling_puck_game.dart` if needed
4. Add mode selection to quick match / private room creation

### Add a New Achievement

1. Add achievement to `Achievement` enum in `lib/models/achievement.dart`
2. Set ID, name, description, icon
3. Create badge logic (track in `player_ratings` table or during match)
4. Display via `AchievementShowcase` in lobby

### Modify Physics

**Friction:** Increase `_frictionPerSecond` (currently 0.42) for slower/stickier feel
**Restitution:** Increase `_restitution` (currently 0.84) for bouncier pucks
**Max Speed:** Adjust `_maxSpeed` (currently 980) to cap ball velocity
**Sub-steps:** Increase `_substeps` for even smoother motion (more CPU cost)

Example: Make game faster
```dart
const _frictionPerSecond = 0.30;    // Less slowdown
const _restitution = 0.90;           // More bouncy
const _maxSpeed = 1200.0;            // Faster max
```

### Add a UI Screen

1. Create new `StatefulWidget` in `lib/ui/`
2. Extend `SupabaseService` for data fetching
3. Add navigation route in `main.dart`
4. Use Material Design 3 / `material_ui` components

### Test a Database Query

```dart
// In debug, call directly:
final rows = await Supabase.instance.client
    .from('player_ratings')
    .select()
    .order('rating', ascending: false)
    .limit(10);
print(rows);
```

## Deployment

### Android
```bash
flutter build apk --release
# APK location: build/app/outputs/flutter-apk/app-release.apk
```

### iOS
```bash
# Must be built on macOS with Xcode
flutter build ipa --release
```

### Web
```bash
flutter build web --release
# Deploy `build/web` to any static host
```

## Testing

### Unit Tests
```bash
flutter test test/physics_test.dart
```

### Integration Tests
```bash
flutter drive --target=test_driver/app.dart
```

## Debugging

### Enable Flutter DevTools
```bash
flutter pub global activate devtools
devtools
# Then: flutter run --profile
```

### Check Realtime Subscriptions
Add logging to `watchRoom()` in `SupabaseService`:
```dart
_channel?.on(RealtimeListenTypes.postgresChanges, (payload) {
  debugPrint('Realtime update: ${payload.newRecord}');
  onRoom(MatchRoom.fromJson(payload.newRecord));
}).subscribe();
```

### Monitor Physics
Add debug overlay to game_screen:
```dart
if (kDebugMode) {
  canvas.drawRect(
    Rect.fromLTWH(10, 10, 100, 60),
    Paint()..color = Colors.black54,
  );
  // Draw FPS, puck positions, velocities
}
```

## Performance Optimization

### Game Loop
- Physics update: ~1-2ms (3 substeps × collision detection)
- Rendering: ~5-8ms (Flame handles efficiently)
- Target: 60 FPS (16.7ms frame budget)

### Network
- State publishing: 100ms (10 Hz) - balance between responsiveness and bandwidth
- Event consumption: 750ms polling - check host's events less frequently
- Real-time subscription: Instant but uses WebSocket

### UI
- Lazy load stats/leaderboard only when viewing lobby
- Cache player ratings locally
- Pagination for match history (load 20 at a time)

## Security Considerations

1. **Never commit `env.json` or service-role keys**
   - `.gitignore` already excludes `env.json`
   - Use `--dart-define-from-file` for secrets

2. **Row-Level Security (RLS)**
   - All tables have RLS enabled
   - Users can only read/write their own data
   - Host validates moves before persisting
   - Rate limiting prevents griefing

3. **Password Security**
   - Minimum 12 characters (enforced by Supabase Auth)
   - Leaked password detection enabled
   - Passwords never logged or stored locally

4. **Data Privacy**
   - GDPR-compliant export with `export_my_data_v2()`
   - Full account deletion via `delete-account` function
   - Privacy notice required at signup

## Troubleshooting

### "Invalid Supabase credentials"
- Check `env.json` has correct URL and anon key
- Ensure the web origin is allowed in Supabase Auth settings

### Physics feels off
- Check if running on web (web has different frame timing)
- Adjust delta clamping in `stepPhysics()` if frame drops
- Increase `_substeps` for stability

### Leaderboard won't load
- Ensure at least one user has `games_played > 0`
- Check RLS policies allow reading other players' ratings
- Verify `get_leaderboard()` function exists in Supabase

### Ratings not updating
- Check `finalize_match()` was called after game ended
- Verify host is sending `winnerId` to `publishState()`
- Look for database errors in Supabase logs

## Contributing

1. Create a feature branch: `git checkout -b feature/my-feature`
2. Make changes and test thoroughly
3. Commit with meaningful messages
4. Push and create a pull request
5. Include changes to README/docs as needed

## Resources

- [Flutter docs](https://flutter.dev/docs)
- [Flame 2D docs](https://flame-engine.org/)
- [Supabase docs](https://supabase.com/docs)
- [Dart language](https://dart.dev/guides)
