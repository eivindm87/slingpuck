import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sling_puck/models/match_room.dart';
import 'package:sling_puck/models/puck_state.dart';
import 'package:sling_puck/ui/leaderboard_widget.dart';
import 'package:sling_puck/ui/match_history_widget.dart';

class PlayerRating {
  PlayerRating({
    required this.rating,
    required this.gamesPlayed,
    required this.wins,
  });

  final num rating;
  final int gamesPlayed;
  final int wins;

  double get winRate => gamesPlayed > 0 ? wins / gamesPlayed : 0;
}

class SupabaseService {
  SupabaseService(this.client);

  final SupabaseClient client;

  Future<PlayerRating?> getPlayerRating(String userId) async {
    final row = await client
        .from('player_ratings')
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    if (row == null) return null;
    return PlayerRating(
      rating: row['rating'] as num,
      gamesPlayed: row['games_played'] as int,
      wins: row['wins'] as int,
    );
  }

  Future<List<LeaderboardEntry>> getLeaderboard({int limit = 50}) async {
    final rows = await client.rpc(
      'get_leaderboard',
      params: {'limit_count': limit},
    ) as List<dynamic>;
    return rows
        .map((row) => LeaderboardEntry(
              rank: row['rank'] as int,
              displayName: row['display_name'] as String,
              rating: row['rating'] as num,
              gamesPlayed: row['games_played'] as int,
              wins: row['wins'] as int,
            ))
        .toList();
  }

  Future<List<MatchHistoryEntry>> getMatchHistory({
    String? userId,
    int limit = 20,
  }) async {
    final query = client.from('match_results').select(
      'id,host_id,guest_id,winner_id,host_rating_before,host_rating_after,guest_rating_before,guest_rating_after,duration_seconds,created_at'
    );

    if (userId != null) {
      query.or('host_id.eq.$userId,guest_id.eq.$userId');
    }

    final rows = await query.order('created_at', ascending: false).limit(limit);

    return (rows as List<dynamic>)
        .map((row) {
          final isHost = row['host_id'] == userId;
          final opponentId = isHost ? row['guest_id'] : row['host_id'];
          final won = row['winner_id'] == userId;
          final ratingBefore = isHost
              ? row['host_rating_before'] as num?
              : row['guest_rating_before'] as num?;
          final ratingAfter = isHost
              ? row['host_rating_after'] as num?
              : row['guest_rating_after'] as num?;

          return MatchHistoryEntry(
            matchId: row['id'] as String,
            opponentName: 'Player $opponentId',
            won: won,
            ratingBefore: ratingBefore,
            ratingAfter: ratingAfter,
            duration: row['duration_seconds'] as int? ?? 0,
            completedAt: DateTime.parse(row['created_at'] as String),
          );
        })
        .toList();
  }

  Future<MatchRoom> createRoom() async {
    final row = await client.rpc('create_room').single();
    return MatchRoom.fromJson(Map<String, dynamic>.from(row));
  }

  Future<MatchRoom> joinRoom(String code) async {
    final row = await client
        .rpc('join_room', params: {'room_code': code.toUpperCase().trim()})
        .single();
    return MatchRoom.fromJson(Map<String, dynamic>.from(row));
  }

  Future<MatchRoom> quickMatch() async {
    final row = await client.rpc('quick_match').single();
    return MatchRoom.fromJson(Map<String, dynamic>.from(row));
  }

  Future<MatchRoom> getRoom(String roomId) async {
    final row = await client.from('rooms').select().eq('id', roomId).single();
    return MatchRoom.fromJson(Map<String, dynamic>.from(row));
  }

  Future<MatchRoom?> resumeRoom(String userId) async {
    final row = await client
        .rpc('get_active_room_for_user', params: {'user_id': userId})
        .maybeSingle();
    return MatchRoom.fromOptionalRpc(
      row == null ? null : Map<String, dynamic>.from(row),
    );
  }

  Future<Map<String, dynamic>?> getMatchState(String roomId) async {
    return await client
        .rpc('get_match_state', params: {'room_id': roomId})
        .maybeSingle();
  }

  Future<List<Map<String, dynamic>>> getUnprocessedEvents(String roomId) async {
    final rows = await client.rpc(
      'get_unprocessed_events',
      params: {'room_id': roomId},
    ) as List<dynamic>;
    return rows.map((r) => Map<String, dynamic>.from(r as Map)).toList();
  }

  Future<Map<String, dynamic>?> finalizeMatch(
    String roomId,
    String winnerId,
  ) async {
    return await client.rpc(
      'finalize_match',
      params: {'room_id': roomId, 'winner_id': winnerId},
    ).single();
  }

  Future<void> publishState(
    String roomId,
    MatchState state, {
    String? winnerId,
  }) async {
    final values = <String, dynamic>{'state': state.toJson()};
    if (winnerId != null) {
      values.addAll({'status': 'finished', 'winner_id': winnerId});
    }
    await client.from('rooms').update(values).eq('id', roomId);
  }

  Future<void> submitLaunch({
    required String roomId,
    required String userId,
    required String puckId,
    required double x,
    required double y,
    required double dx,
    required double dy,
  }) async {
    await client.from('room_events').insert({
      'room_id': roomId,
      'user_id': userId,
      'kind': 'launch',
      'payload': {'puck_id': puckId, 'x': x, 'y': y, 'dx': dx, 'dy': dy},
    });
  }

  Future<List<Map<String, dynamic>>> consumeGuestLaunches(
    String roomId,
    String guestId,
  ) async {
    final rows = await client
        .from('room_events')
        .select()
        .eq('room_id', roomId)
        .eq('user_id', guestId)
        .isFilter('processed_at', null)
        .order('id')
        .limit(50);
    return (rows as List<dynamic>)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
  }

  Future<void> markEventProcessed(int eventId) =>
      client.rpc(
        'mark_room_event_processed',
        params: {'event_id': eventId},
      );

  Future<void> leaveRoom(String roomId) =>
      client.rpc('leave_room', params: {'target_room_id': roomId});

  Future<void> exportAccountData() async {
    final data = await client.rpc('export_my_data_v2');
    final jsonStr = (data as Map<String, dynamic>).toString();
    await SharePlus.instance.share(
      ShareParams(
        title: 'Sling Puck account data - $DateTime.now()',
        text: jsonStr,
      ),
    );
  }

  Future<void> deleteAccount() async {
    final response = await client.functions.invoke('delete-account');
    if (response.status < 200 || response.status >= 300) {
      throw Exception('Account deletion failed (${response.status}).');
    }
    await client.auth.signOut();
  }

  RealtimeChannel watchRoom(
    MatchRoom room, {
    required void Function(MatchRoom) onRoom,
    required void Function() onEvent,
  }) {
    return client
        .channel('room:${room.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'rooms',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: room.id,
          ),
          callback: (payload) => onRoom(
            MatchRoom.fromJson(payload.newRecord),
          ),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'room_events',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'room_id',
            value: room.id,
          ),
          callback: (_) => onEvent(),
        )
      ..subscribe();
  }
}
