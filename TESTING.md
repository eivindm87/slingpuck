# Testing Guide

## Unit Tests

### Physics Tests
Run with: `flutter test test/physics_test.dart`

Key test cases already in place:

**Ball Movement**
- Ball moves in direction of velocity
- Friction decays velocity each frame
- Velocity below 2 units/sec stops to zero

**Wall Collisions**
- Left/right walls bounce ball with restitution
- Top/bottom walls bounce outside goal zone
- Ball reflects with correct angle

**Goal Scoring**
- Pucks passing through goal opening score (new!)
- **Own-goal prevention**: Only opponent scores when puck enters their goal
- Example: If teal puck enters top goal, coral scores (not teal)

**Puck Collisions**
- Two pucks detect collision at distance = radius sum
- Momentum exchanges via impulse calculation
- Separation prevents overlap

### Integration Test Cases to Add

```dart
// test/game_integration_test.dart

void main() {
  group('Full Game Flow', () {
    testWidgets('User can play offline demo', (tester) async {
      // 1. Launch app
      // 2. Tap "TRY OFFLINE DEMO"
      // 3. Verify game board appears
      // 4. Pull and release a puck
      // 5. Verify puck moves
      // 6. Verify score updates when goal scored
    });

    testWidgets('Authentication flow works', (tester) async {
      // 1. Tap "Sign Up"
      // 2. Enter email, password, display name
      // 3. Accept privacy notice
      // 4. Verify success message
      // 5. Verify redirected to lobby
    });

    testWidgets('Quick match creates room', (tester) async {
      // 1. Sign in
      // 2. Tap "QUICK MATCH"
      // 3. Verify room code displayed
      // 4. Verify "waiting for opponent" state
    });

    testWidgets('Rating updates after match', (tester) async {
      // 1. Play complete match (host player)
      // 2. Win game
      // 3. Return to lobby
      // 4. Verify rating increased
      // 5. Verify win count incremented
    });

    testWidgets('Own-goal does not score', (tester) async {
      // 1. Host player shoots coral puck into top goal
      // 2. Puck passes through goal opening
      // 3. Verify teal score increases (not coral)
      // 4. Verify coral score stays same
    });

    testWidgets('Board rotates for guest player', (tester) async {
      // 1. Join as guest (second player)
      // 2. Verify board is rotated 180°
      // 3. Guest's pucks are at bottom
      // 4. Guest control is inverted
    });

    testWidgets('Leaderboard displays top players', (tester) async {
      // 1. Navigate to lobby
      // 2. Scroll to leaderboard widget
      // 3. Verify top 10 players sorted by rating
      // 4. Verify rank, rating, win count shown
    });

    testWidgets('Match history shows recent games', (tester) async {
      // 1. Play 3 matches (mix of wins/losses)
      // 2. Return to lobby
      // 3. Verify last 3 matches in history
      // 4. Verify W/L indicators correct
      // 5. Verify rating changes displayed
    });

    testWidgets('Settings dialog updates display name', (tester) async {
      // 1. Open settings
      // 2. Change display name
      // 3. Save
      // 4. Verify success message
      // 5. Verify new name appears in lobby
    });

    testWidgets('Data export works', (tester) async {
      // 1. After playing matches, tap menu
      // 2. Select "Export Account Data"
      // 3. Verify JSON format
      // 4. Verify contains profile, ratings, match history
    });

    testWidgets('Account deletion works', (tester) async {
      // 1. Open settings
      // 2. Tap "Delete Account"
      // 3. Confirm deletion
      // 4. Verify logged out
      // 5. Verify user gone from database
    });
  });
}
```

## Manual Testing Checklist

### Offline Demo
- [ ] Launch app
- [ ] Select "TRY OFFLINE DEMO"
- [ ] Pull puck backward
- [ ] Release and watch it move
- [ ] Hit opponent's pucks
- [ ] Get ball into goal
- [ ] Verify score updates
- [ ] First to 4 wins
- [ ] Match complete screen shows winner

### Online Gameplay (Two Players)
- [ ] Player A: Create account, sign in
- [ ] Player B: Create account, sign in
- [ ] Player A: Tap "QUICK MATCH", copy code
- [ ] Player B: Join with code
- [ ] Player A: Board normal (teal at top)
- [ ] Player B: Board rotated 180° (teal at top from their view)
- [ ] Both can control their pucks
- [ ] Player A shoots first
- [ ] Puck moves realtime for both
- [ ] Score updates for both
- [ ] Game ends when first player reaches 4
- [ ] Winner shown for both
- [ ] Both ratings updated

### Ratings
- [ ] New player starts at 1500 rating
- [ ] Win match: rating increases 7-32 points
- [ ] Loss match: rating decreases 7-32 points
- [ ] Record shows W/L count
- [ ] Leaderboard sorted by rating
- [ ] Bracket correctly shown (Beginner/Intermediate/etc)

### Physics
- [ ] Pucks accelerate when pulled
- [ ] Faster pull = faster puck
- [ ] Pucks slow down over time (friction)
- [ ] Pucks bounce off walls
- [ ] Pucks collide and exchange momentum
- [ ] Ball doesn't overspeed (capped)
- [ ] Smooth motion (no jank)

### Scoring (Anti own-goal)
- [ ] Host (coral) shoots coral puck up
- [ ] Puck enters top goal
- [ ] Teal score +1 (opponent)
- [ ] Coral score stays 0 (not scored against self)
- [ ] Guest (teal) shoots teal puck down
- [ ] Puck enters bottom goal
- [ ] Coral score +1 (opponent)
- [ ] Teal score stays same

### Board Perspective
- [ ] Host sees: coral at bottom, teal at top
- [ ] Host controls: coral (bottom) pucks
- [ ] Guest sees: teal at bottom, coral at top (rotated)
- [ ] Guest controls: teal (bottom from their view) pucks
- [ ] Touch input works correctly when rotated

### UI/UX
- [ ] Stats displayed in lobby
- [ ] Leaderboard loads and displays correctly
- [ ] Match history shows recent games
- [ ] Settings dialog opens and updates work
- [ ] Network status indicator shows connection
- [ ] Error messages are clear
- [ ] No lag or delays in UI

### Edge Cases
- [ ] Player A disconnects mid-game → shows "Reconnecting"
- [ ] Network reconnects → game state recovered
- [ ] Player leaves room → opponent sees disconnect
- [ ] Player deletes account → all data removed
- [ ] Very fast shots (rate limit) → error message
- [ ] Multiple pucks colliding → all react correctly
- [ ] Puck velocity approaches zero → stops moving

## Performance Testing

### Profiling
```bash
flutter run --profile
# In DevTools: Performance tab
# Check frame time (target <16.7ms)
# Identify slow frames
```

### Benchmarking
- Physics calculations: Should take <2ms
- Rendering: Should take <5ms
- Realtime sync: Updates within 100ms
- UI rebuild: State changes reflected <50ms

### Load Testing
- Play 10+ matches in succession
- Verify memory doesn't grow excessively
- Check for memory leaks
- Leaderboard with 1000+ players should still load in <2s

## Regression Tests

After any change, verify:
1. Offline demo still works
2. Own-goals still prevented
3. Physics feels the same
4. Ratings still update correctly
5. No new crashes or errors
6. Leaderboard displays correctly
7. Match history works
8. All UI screens load

## Continuous Integration

Add to CI pipeline (GitHub Actions):
```yaml
- name: Flutter analyze
  run: flutter analyze

- name: Flutter test
  run: flutter test

- name: Build APK
  run: flutter build apk --release

- name: Build web
  run: flutter build web --release
```

This ensures every commit is tested before merge.
