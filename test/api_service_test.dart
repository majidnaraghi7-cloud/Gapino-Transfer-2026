import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gapino/api_service.dart';

void main() {
  final api = ApiService.instance;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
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
}
