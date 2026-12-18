import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sling_puck/models/match_room.dart';
import 'package:sling_puck/models/puck_state.dart';

class SupabaseService {
  SupabaseService(this.client);

  final SupabaseClient client;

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

  Future<MatchRoom?> resumeRoom(String userId) async {
    final row = await client
        .from('rooms')
        .select()
        .or('host_id.eq.$userId,guest_id.eq.$userId')
        .inFilter('status', ['waiting', 'active'])
        .order('updated_at')
        .limit(1)
        .maybeSingle();
    return row == null
        ? null
        : MatchRoom.fromJson(Map<String, dynamic>.from(row));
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
    required double dx,
    required double dy,
  }) async {
    await client.from('room_events').insert({
      'room_id': roomId,
      'user_id': userId,
      'kind': 'launch',
      'payload': {'puck_id': puckId, 'dx': dx, 'dy': dy},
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
    final data = await client.rpc('export_my_data');
    await SharePlus.instance.share(
      ShareParams(
        title: 'Sling Puck account data',
        text: data.toString(),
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
