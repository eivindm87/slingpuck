import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sling_puck/models/match_room.dart';
import 'package:sling_puck/models/puck_state.dart';
import 'package:sling_puck/ui/game_screen.dart';

void main() {
  const hostId = '11111111-1111-4111-8111-111111111111';
  const guestId = '22222222-2222-4222-8222-222222222222';

  MatchRoom room({String? guest = guestId}) => MatchRoom.fromJson({
    'id': 'room-1',
    'code': 'ABC123',
    'host_id': hostId,
    'guest_id': guest,
    'status': guest == null ? 'waiting' : 'active',
    'winner_id': null,
    'state': <String, dynamic>{},
    'updated_at': '2026-12-29T12:00:00Z',
  });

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

  test('room identifies the other participant and rejects unrelated users', () {
    final match = room();
    expect(match.opponentIdFor(hostId), guestId);
    expect(match.opponentIdFor(guestId), hostId);
    expect(room(guest: null).opponentIdFor(hostId), isNull);
    expect(() => match.opponentIdFor('other-user'), throwsStateError);
  });

  testWidgets('online player IDs follow the viewer above and below the board', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Widget labels(String viewer) => MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            MatchPlayerLabel(
              room: room(),
              currentUserId: viewer,
              isOpponent: true,
              team: Team.teal,
              count: 5,
            ),
            const Spacer(),
            MatchPlayerLabel(
              room: room(),
              currentUserId: viewer,
              isOpponent: false,
              team: Team.coral,
              count: 4,
            ),
          ],
        ),
      ),
    );

    await tester.pumpWidget(labels(hostId));
    expect(find.text('OPPONENT · ICE'), findsOneWidget);
    expect(find.text('YOU · FIRE'), findsOneWidget);
    expect(tester.getTopLeft(find.text(guestId)).dy, lessThan(320));
    expect(tester.getTopLeft(find.text(hostId)).dy, greaterThan(320));
    expect(find.text('5 PUCKS'), findsOneWidget);
    expect(find.text('4 PUCKS'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(labels(guestId));
    expect(tester.getTopLeft(find.text(hostId)).dy, lessThan(320));
    expect(tester.getTopLeft(find.text(guestId)).dy, greaterThan(320));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a missing opponent is shown as waiting, not a fake ID', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MatchPlayerLabel(
            room: room(guest: null),
            currentUserId: hostId,
            isOpponent: true,
            team: Team.teal,
            count: 5,
          ),
        ),
      ),
    );
    expect(find.text('Waiting for opponent'), findsOneWidget);
  });
}
