import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'mystery_case_engine.dart';

/// Device-local checkpoint for Mystery Case. It contains gameplay progress,
/// never account credentials or private profile information.
class MysteryCaseProgressStore {
  MysteryCaseProgressStore({String? ownerId, int stage = 1})
      : _storageKey =
            'gapino.mystery_case.chapter_01.v1.${_scope(ownerId)}${stage <= 1 ? '' : '.stage_$stage'}';

  final String _storageKey;

  static String _scope(String? ownerId) {
    if (ownerId == null || ownerId.isEmpty) return 'guest';
    return base64Url.encode(utf8.encode(ownerId)).replaceAll('=', '');
  }

  Future<Map<String, dynamic>?> load() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_storageKey);
    if (encoded == null || encoded.isEmpty) return null;
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      await preferences.remove(_storageKey);
    }
    return null;
  }

  Future<void> save({
    required MysteryCaseEngine engine,
    required bool solved,
    required MysteryOutcome? outcome,
    bool rewardGranted = false,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_storageKey, jsonEncode({
      'version': 1,
      'engine': engine.toMap(),
      'solved': solved,
      'outcome': outcome?.name,
      'rewardGranted': rewardGranted,
    }));
  }

  Future<void> clear() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_storageKey);
  }
}
