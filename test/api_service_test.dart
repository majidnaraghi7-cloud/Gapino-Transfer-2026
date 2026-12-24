import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gapino/api_service.dart';

void main() {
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
  test('profile update rejects a display name longer than 80 characters', () async {
    await expectLater(
      api.updateMyProfile(displayName: List.filled(81, 'a').join(), bio: '', avatarUrl: ''),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('profile update rejects a bio longer than 300 characters', () async {
    await expectLater(
      api.updateMyProfile(displayName: 'Valid Name', bio: List.filled(301, 'b').join(), avatarUrl: ''),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('profile update rejects non-HTTPS and malformed avatar URLs', () async {
    await expectLater(
      api.updateMyProfile(displayName: 'Valid Name', bio: '', avatarUrl: 'http://example.com/avatar.png'),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      api.updateMyProfile(displayName: 'Valid Name', bio: '', avatarUrl: 'not a url'),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('profile update rejects avatar URLs longer than 2048 characters', () async {
    final longUrl = 'https://example.com/' + List.filled(2030, 'a').join();
    await expectLater(
      api.updateMyProfile(displayName: 'Valid Name', bio: '', avatarUrl: longUrl),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('profile update rejects avatar URLs containing credentials', () async {
    await expectLater(
      api.updateMyProfile(
        displayName: 'Valid Name',
        bio: '',
        avatarUrl: 'https://user:pass@example.com/avatar.png',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });



}
