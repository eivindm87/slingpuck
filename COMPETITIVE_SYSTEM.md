# Slingpuck Competitive System

## Rating System

Slingpuck uses the **Elo rating system** for competitive matchmaking and skill-based ranking.

### Initial Rating
- New players start with a rating of **1500**
- Ratings range from 100 to 2900

### Rating Changes
After each match:
```
Expected win probability for player A:
E_A = 1 / (1 + 10^((rating_B - rating_A) / 400))

New rating:
rating_A' = rating_A + K × (score - E_A)
```

Where:
- **K-factor = 32** (standard for most players)
- **score = 1.0** for a win, **0.0** for a loss
- **E_A** is the expected probability of winning

### Example
- Player A (1600) beats Player B (1400)
- E_A = 1 / (1 + 10^(-200/400)) ≈ 0.76
- A gained: 32 × (1 - 0.76) = **7.68 points** → 1607.68
- B lost: 32 × (0 - 0.24) = **-7.68 points** → 1392.32

Upsets are rewarded more:
- If lower-rated player wins: larger gains
- If higher-rated player wins: smaller gains

## Skill Brackets

Players are classified by rating:

| Bracket | Rating Range |
|---------|--------------|
| Beginner | < 1200 |
| Intermediate | 1200 - 1499 |
| Advanced | 1500 - 1799 |
| Expert | 1800 - 2099 |
| Master | 2100+ |

## Matchmaking

### Quick Match Algorithm
1. Find waiting rooms created in the last 15 minutes
2. Prefer rooms where opponent rating is closest to yours
3. First match found (oldest waiting) plays first
4. Create a new room if no suitable opponent found

### Private Rooms
- Create a room with a 6-character code
- Share code with specific opponent
- Ratings still update after match

### Anti-Cheat Measures
- Host simulates physics and validates all moves
- Server-side match finalization prevents rating manipulation
- Shot events are rate-limited (12 shots per 5 seconds max)
- RLS ensures players only control their own moves

## Rating Persistence

Ratings are stored server-side and survive:
- App closures
- Network disconnects
- Device changes

Each match updates:
- Player ratings
- Win/loss count
- Games played counter
- Match history with timestamps

## Fair Competition

The system is designed for **casual competitive play**, not professional tournaments:
- Simple Elo without volatility decay
- Quick rating updates (immediate after match)
- Transparent bracket classification
- Resistant to griefing due to rate limiting

For professional play, consider:
- Glicko-2 with seasonal updates
- Skill uncertainty tracking
- Longer rating stabilization periods
- Server-authoritative physics simulation
