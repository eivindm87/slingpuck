import 'package:flutter_test/flutter_test.dart';
import 'package:sling_puck/models/match_room.dart';

void main() {
  test('an empty room RPC result means there is no match to resume', () {
    expect(MatchRoom.fromOptionalRpc(null), isNull);
    expect(
      MatchRoom.fromOptionalRpc({
        'id': null,
        'code': null,
        'host_id': null,
        'guest_id': null,
        'status': null,
        'winner_id': null,
        'state': null,
        'created_at': null,
        'updated_at': null,
      }),
      isNull,
    );
  });

  test('a waiting room is still resumed', () {
    final room = MatchRoom.fromOptionalRpc({
      'id': 'room-1',
      'code': 'ABC123',
      'host_id': 'player-1',
      'guest_id': null,
      'status': 'waiting',
      'winner_id': null,
      'state': <String, dynamic>{},
      'updated_at': '2026-12-29T12:00:00Z',
    });
    expect(room?.id, 'room-1');
    expect(room?.status, RoomStatus.waiting);
  });

  test('partially populated room responses still surface an error', () {
    expect(
      () => MatchRoom.fromOptionalRpc({'id': null, 'status': 'active'}),
      throwsA(isA<TypeError>()),
    );
  });
}
