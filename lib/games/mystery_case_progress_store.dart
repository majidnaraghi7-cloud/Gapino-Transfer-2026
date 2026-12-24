import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'mystery_case_engine.dart';

/// Device-local checkpoint for Mystery Case. It contains gameplay progress,
/// never account credentials or private profile information.
class MysteryCaseProgressStore {
  MysteryCaseProgressStore({String? ownerId})
      : _storageKey = 'gapino.mystery_case.chapter_01.v1.${Uri.encodeComponent(ownerId?.trim().isNotEmpty == true ? ownerId!.trim() : 'guest')}';

  final String _storageKey;

  Future<Map<String, dynamic>?> load() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_storageKey);
    if (encoded == null || encoded.isEmpty) return null;

    // Treat persisted checkpoints as untrusted input. Keep malformed or
    // unsupported data intact for recovery instead of silently deleting it
    // and starting a fresh case over the player's previous progress.
    final Object? decoded;
    try {
      decoded = jsonDecode(encoded);
    } on FormatException {
      throw const FormatException('ذخیره پیشرفت پرونده قابل خواندن نیست.');
    }
    if (decoded is! Map<String, dynamic> ||
        decoded['version'] != 1 ||
        decoded['engine'] is! Map<String, dynamic> ||
        decoded['solved'] is! bool ||
        (decoded['outcome'] != null &&
            !MysteryOutcome.values.any(
              (value) => value.name == decoded['outcome'],
            ))) {
      throw const FormatException('ساختار ذخیره پیشرفت پرونده معتبر نیست.');
    }
    return decoded;
  }

  Future<void> save({
    required MysteryCaseEngine engine,
    required bool solved,
    required MysteryOutcome? outcome,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final persisted = await preferences.setString(_storageKey, jsonEncode({
      'version': 1,
      'engine': engine.toMap(),
      'solved': solved,
      'outcome': outcome?.name,
    }));
    if (!persisted) {
      throw StateError('ذخیره پیشرفت پرونده در حافظه دستگاه انجام نشد.');
    }
  }

  Future<void> clear() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_storageKey);
  }
}
