import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gapino/api_service.dart';

void main() {
  group('API request and report guards', () {
    test('allows public requests without a session', () {
      expect(canIssueAuthenticatedRequest(requiresAuth: false, isLoggedIn: false), isTrue);
    });

    test('blocks protected requests without a session', () {
      expect(canIssueAuthenticatedRequest(requiresAuth: true, isLoggedIn: false), isFalse);
      expect(canIssueAuthenticatedRequest(requiresAuth: true, isLoggedIn: true), isTrue);
    });

    test('accepts reports with a target and a non-empty reason', () {
      expect(isValidReportSubmission(targetUserId: 'user-1', reason: 'Spam'), isTrue);
      expect(isValidReportSubmission(messageId: 'message-1', reason: 'Abuse'), isTrue);
    });

    test('rejects reports with missing targets or blank fields', () {
      expect(isValidReportSubmission(reason: 'Spam'), isFalse);
      expect(isValidReportSubmission(targetUserId: ' ', reason: 'Spam'), isFalse);
      expect(isValidReportSubmission(messageId: 'message-1', reason: '  '), isFalse);
      expect(isValidReportSubmission(targetUserId: 'user-1', messageId: ' ', reason: 'Spam'), isFalse);
    });
  });

  group('game reward claim validation', () {
    const validId = '550e8400-e29b-41d4-a716-446655440000';

    test('accepts supported games with a canonical UUID', () {
      expect(isValidGameRewardClaim(
        game: 'speed_race', resultId: validId, completed: true, score: 420,
      ), isTrue);
      expect(isValidGameRewardClaim(
        game: 'mystery_case', resultId: validId, completed: true, score: 80,
      ), isTrue);
    });

    test('rejects malformed UUIDs, unsupported games and invalid scores', () {
      expect(isValidGameRewardClaim(
        game: 'speed_race', resultId: 'not-a-uuid-000000000000000000000000',
        completed: true, score: 1,
      ), isFalse);
      expect(isValidGameRewardClaim(
        game: 'unknown', resultId: validId, completed: true, score: 1,
      ), isFalse);
      expect(isValidGameRewardClaim(
        game: 'speed_race', resultId: validId, completed: true, score: -1,
      ), isFalse);
      expect(isValidGameRewardClaim(
        game: 'speed_race', resultId: validId, completed: true, score: 100001,
      ), isFalse);
    });

    test('rejects incomplete results for both games', () {
      for (final game in ['speed_race', 'mystery_case']) {
        expect(isValidGameRewardClaim(
          game: game, resultId: validId, completed: false, score: 20,
        ), isFalse);
      }
    });

    test('rejects an incomplete Mystery Case result', () {
      expect(isValidGameRewardClaim(
        game: 'mystery_case', resultId: validId, completed: false, score: 20,
      ), isFalse);
    });
  });

  group('offline outbox entry validation', () {
    const validEntry = <String, dynamic>{
      'owner_user_id': 'account-a',
      'kind': 'room',
      'destination_id': 'room-7',
      'body': 'Hello offline',
      'client_message_id': 'client-123',
    };

    test('accepts a complete room message entry', () {
      expect(isValidOutboxEntry(validEntry), isTrue);
    });

    test('accepts a complete private conversation entry', () {
      expect(
        isValidOutboxEntry({...validEntry, 'kind': 'conversation'}),
        isTrue,
      );
    });

    test('rejects unknown message kinds instead of guessing a destination', () {
      expect(isValidOutboxEntry({...validEntry, 'kind': 'unknown'}), isFalse);
    });

    test('rejects entries with missing destination or client id', () {
      final missingDestination = Map<String, dynamic>.from(validEntry)
        ..remove('destination_id');
      final missingClientId = Map<String, dynamic>.from(validEntry)
        ..remove('client_message_id');
      expect(isValidOutboxEntry(missingDestination), isFalse);
      expect(isValidOutboxEntry(missingClientId), isFalse);
    });

    test('rejects entries with blank message bodies or missing owners', () {
      expect(isValidOutboxEntry({...validEntry, 'body': '  '}), isFalse);
      final missingOwner = Map<String, dynamic>.from(validEntry)
        ..remove('owner_user_id');
      expect(isValidOutboxEntry(missingOwner), isFalse);
    });
  });

  final api = ApiService.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await api.logout();
    api.currentUser = null;
  });

  test('restore clears a token when the cached profile is malformed', () async {
    SharedPreferences.setMockInitialValues({
      'gapino_token': 'stale-token',
      'gapino_user': '{not-valid-json',
    });

    await api.restore();

    expect(api.isLoggedIn, isFalse);
    expect(api.currentUser, isNull);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('gapino_token'), isNull);
    expect(prefs.getString('gapino_user'), isNull);
  });

  test('restore clears an orphaned token when no cached profile exists', () async {
    SharedPreferences.setMockInitialValues({
      'gapino_token': 'orphaned-token',
    });

    await api.restore();

    expect(api.isLoggedIn, isFalse);
    expect(api.currentUser, isNull);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('gapino_token'), isNull);
  });

  test('restore clears an in-memory account when the cached profile is missing', () async {
    api.currentUser = {'id': 'previous-user', 'display_name': 'Previous User'};
    SharedPreferences.setMockInitialValues({
      'gapino_token': 'orphaned-token',
    });

    await api.restore();

    expect(api.isLoggedIn, isFalse);
    expect(api.currentUser, isNull);
  });

  test('restore preserves a valid cached account and token', () async {
    SharedPreferences.setMockInitialValues({
      'gapino_token': 'valid-test-token',
      'gapino_user': '{"id":"user-123","display_name":"Test User"}',
    });

    await api.restore();

    expect(api.isLoggedIn, isTrue);
    expect(api.currentUser?['id'], 'user-123');
  });

  test('offline room messages are queued for the active account and shown as pending', () async {
    SharedPreferences.setMockInitialValues({
      'gapino_token': 'account-a-token',
      'gapino_user': '{"id":"account-a","display_name":"Account A"}',
    });
    await api.restore();

    await api.sendRoomMessage('room-7', 'Offline hello');

    final prefs = await SharedPreferences.getInstance();
    final queue = (prefs.getString('gapino_outbox') == null)
        ? <dynamic>[]
        : (jsonDecode(prefs.getString('gapino_outbox')!) as List);
    expect(queue, hasLength(1));
    expect(queue.single['owner_user_id'], 'account-a');
    expect(queue.single['destination_id'], 'room-7');

    final visible = await api.messages('room-7');
    expect(visible, hasLength(1));
    expect(visible.single['body'], 'Offline hello');
    expect(visible.single['status'], 'pending');
  });

  test('queued messages from a previous account are hidden after account switch', () async {
    SharedPreferences.setMockInitialValues({
      'gapino_token': 'account-a-token',
      'gapino_user': '{"id":"account-a","display_name":"Account A"}',
    });
    await api.restore();
    await api.sendRoomMessage('room-7', 'Private queued message');

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gapino_token', 'account-b-token');
    await prefs.setString(
      'gapino_user',
      '{"id":"account-b","display_name":"Account B"}',
    );
    await api.restore();

    final visibleToAccountB = await api.messages('room-7');
    expect(visibleToAccountB, isEmpty);

    final queue = jsonDecode(prefs.getString('gapino_outbox')!) as List;
    expect(queue, hasLength(1));
    expect(queue.single['owner_user_id'], 'account-a');
  });

  test('sending an offline message without a valid account is rejected', () async {
    await expectLater(
      api.sendRoomMessage('room-7', 'Should not be queued'),
      throwsA(isA<StateError>()),
    );
  });
  test('offline room messages retain enqueue order in the outbox', () async {
    SharedPreferences.setMockInitialValues({
      'gapino_token': 'account-a-token',
      'gapino_user': '{"id":"account-a","display_name":"Account A"}',
    });
    await api.restore();

    await api.sendRoomMessage('room-7', 'First message');
    await api.sendRoomMessage('room-7', 'Second message');
    await api.sendRoomMessage('room-7', 'Third message');

    final prefs = await SharedPreferences.getInstance();
    final queue = jsonDecode(prefs.getString('gapino_outbox')!) as List;

    expect(
      queue.map((item) => item['body']).toList(),
      ['First message', 'Second message', 'Third message'],
    );
    expect(
      queue.map((item) => item['client_message_id']).toSet(),
      hasLength(3),
    );
  });

}
