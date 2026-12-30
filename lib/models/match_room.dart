import 'package:sling_puck/models/puck_state.dart';

enum RoomStatus { waiting, active, finished, cancelled }

class MatchRoom {
  const MatchRoom({
    required this.id,
    required this.code,
    required this.hostId,
    required this.guestId,
    required this.status,
    required this.winnerId,
    required this.state,
    required this.updatedAt,
  });

  factory MatchRoom.fromJson(Map<String, dynamic> json) {
    final rawState = Map<String, dynamic>.from(json['state'] as Map? ?? const {});
    return MatchRoom(
      id: json['id'] as String,
      code: json['code'] as String,
      hostId: json['host_id'] as String,
      guestId: json['guest_id'] as String?,
      status: RoomStatus.values.firstWhere(
        (value) => value.name == json['status'],
        orElse: () => RoomStatus.cancelled,
      ),
      winnerId: json['winner_id'] as String?,
      state: rawState.isEmpty ? MatchState.initial() : MatchState.fromJson(rawState),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  static MatchRoom? fromOptionalRpc(Map<String, dynamic>? json) {
    if (json == null ||
        (json.isNotEmpty && json.values.every((value) => value == null))) {
      return null;
    }
    return MatchRoom.fromJson(json);
  }

  final String id;
  final String code;
  final String hostId;
  final String? guestId;
  final RoomStatus status;
  final String? winnerId;
  final MatchState state;
  final DateTime updatedAt;

  String? opponentIdFor(String userId) {
    if (userId == hostId) return guestId;
    if (userId == guestId) return hostId;
    throw StateError('The current user is not a participant in this room.');
  }

  int seatFor(String userId) => hostId == userId ? 0 : 1;
}
