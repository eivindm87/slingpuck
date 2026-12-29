# Slingpuck API Documentation

## Base URL
```
https://<your-project>.supabase.co
```

Authentication: Include Supabase JWT token in `Authorization: Bearer <token>` header.

## Endpoints

### Authentication

#### Sign Up
```
POST /auth/v1/signup
{
  "email": "player@example.com",
  "password": "SecurePassword123",
  "data": {
    "display_name": "PlayerName",
    "privacy_accepted_at": "2026-12-29T12:00:00Z"
  }
}
```

#### Sign In
```
POST /auth/v1/token?grant_type=password
{
  "email": "player@example.com",
  "password": "SecurePassword123"
}
```

#### Sign Out
```
POST /auth/v1/logout
```

### Rooms (Matchmaking)

#### Create Room
```
POST /functions/v1/create_room
```
Returns: `MatchRoom` with 6-character code and status 'waiting'

#### Join Room
```
POST /functions/v1/join_room
{
  "room_code": "ABC123"
}
```
Returns: `MatchRoom` with status 'active'

#### Quick Match
```
POST /functions/v1/quick_match
```
Returns: `MatchRoom` - either existing waiting room or new room

#### Leave Room
```
POST /functions/v1/leave_room
{
  "target_room_id": "uuid"
}
```
Updates room status to 'cancelled' or 'finished' based on context.

### Game State

#### Publish Match State
```
PUT /rest/v1/rooms?id=eq.<room_id>
{
  "state": {
    "pucks": [...],
    "scores": {"coral": 2, "teal": 1},
    "version": 15
  },
  "status": "active"
}
```

#### Get Match State
```
POST /functions/v1/get_match_state
{
  "room_id": "uuid"
}
```
Returns: Latest game state JSON

#### Finalize Match
```
POST /functions/v1/finalize_match
{
  "room_id": "uuid",
  "winner_id": "uuid"
}
```
Returns: `MatchResult` with updated ratings for both players

### Events (Game Actions)

#### Submit Shot
```
POST /rest/v1/room_events
{
  "room_id": "uuid",
  "user_id": "uuid",
  "kind": "launch",
  "payload": {
    "puck_id": "coral-0",
    "dx": -50.5,
    "dy": 75.3
  }
}
```
Validation:
- `-92 ≤ dx, dy ≤ 92` (pull distance in game units)
- Rate limit: max 12 shots per 5 seconds

#### Get Unprocessed Events
```
POST /functions/v1/get_unprocessed_events
{
  "room_id": "uuid"
}
```
Returns: Array of events with `id`, `kind`, `payload`, `created_at`

### Ratings & Statistics

#### Get Player Rating
```
GET /rest/v1/player_ratings?user_id=eq.<user_id>&select=*
```
Returns: `PlayerRating` with current rating, games played, wins

#### Get Leaderboard
```
POST /functions/v1/get_leaderboard
{
  "limit_count": 50
}
```
Returns: Array of `LeaderboardEntry` ordered by rating (highest first)

#### Get Match History
```
GET /rest/v1/match_results?or=(host_id.eq.<user_id>,guest_id.eq.<user_id>)&order=created_at.desc&limit=20
```
Returns: Array of past match results with rating deltas

### Profile

#### Get Own Profile
```
GET /rest/v1/profiles?id=eq.<user_id>&select=*
```
Returns: `Profile` with display name and timestamps

#### Update Profile
```
PATCH /auth/v1/user
{
  "data": {
    "display_name": "NewName"
  }
}
```

### Data & Privacy

#### Export Account Data
```
POST /functions/v1/export_my_data_v2
```
Returns: JSON object with:
- Profile info
- Current ratings
- Match history (20 most recent)
- Event log

#### Delete Account
```
POST /functions/v1/delete-account
```
⚠️ Irreversible. Deletes:
- Auth user
- Profile
- All rooms (via cascade)
- All events (via cascade)
- All ratings (via cascade)
- Match results (via cascade)

## Real-time Subscriptions

### Room Updates
```
SUBSCRIBE TO rooms WHERE id = $1
```
Triggered by: Status changes, state updates, winner assignment

### Event Stream
```
SUBSCRIBE TO room_events WHERE room_id = $1
```
Triggered by: New shot events

## Error Handling

Standard HTTP status codes:
- **200** OK - Request succeeded
- **400** Bad Request - Invalid parameters
- **401** Unauthorized - Missing/invalid token
- **403** Forbidden - Insufficient permissions (RLS policy denied)
- **404** Not Found - Resource doesn't exist
- **409** Conflict - Operation conflicts with current state
- **429** Too Many Requests - Rate limit exceeded (12 shots/5s)
- **500** Internal Server Error - Server error

Error response format:
```json
{
  "code": "error_code",
  "message": "Human-readable error message"
}
```

## Rate Limits

- **Shot events**: 12 per 5 seconds per user
- **API calls**: Standard Supabase limits (varies by plan)
- **Realtime messages**: Supabase limits

Exceeding limits returns HTTP 429.

## Data Types

### MatchRoom
```dart
{
  "id": "uuid",
  "code": "ABC123",
  "host_id": "uuid",
  "guest_id": "uuid",
  "status": "waiting|active|finished|cancelled",
  "winner_id": "uuid",
  "state": {
    "pucks": [{...}],
    "scores": {"coral": int, "teal": int},
    "version": int
  },
  "created_at": "ISO8601",
  "updated_at": "ISO8601"
}
```

### PlayerRating
```dart
{
  "user_id": "uuid",
  "rating": 1500.0,
  "games_played": 42,
  "wins": 25,
  "created_at": "ISO8601",
  "updated_at": "ISO8601"
}
```

### MatchResult
```dart
{
  "id": "uuid",
  "room_id": "uuid",
  "host_id": "uuid",
  "guest_id": "uuid",
  "winner_id": "uuid",
  "host_rating_before": 1500.0,
  "host_rating_after": 1508.5,
  "guest_rating_before": 1450.0,
  "guest_rating_after": 1441.5,
  "duration_seconds": 180,
  "finalized_at": "ISO8601"
}
```
