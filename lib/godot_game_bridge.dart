import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'api_service.dart';

/// Two-way bridge between Gapino's Flutter shell and the embedded Godot runtime.
///
/// Stage authorization and coin debits remain exclusively in GameStagesPage
/// and the existing server API. This bridge only launches an already-selected
/// game/stage and returns its result.
class GodotGameResult {
  const GodotGameResult({
    required this.gameCode,
    required this.stage,
    required this.score,
    required this.status,
    required this.durationSeconds,
    required this.launchId,
  });

  final String gameCode;
  final int stage;
  final int score;
  final String status;
  final int durationSeconds;
  final String launchId;

  factory GodotGameResult.fromMap(Map<String, dynamic> map) {
    return GodotGameResult(
      gameCode: map['gameCode']?.toString() ?? '',
      stage: int.tryParse(map['stage']?.toString() ?? '') ?? 0,
      score: int.tryParse(map['score']?.toString() ?? '') ?? 0,
      status: map['status']?.toString() ?? 'unknown',
      durationSeconds:
          int.tryParse(map['durationSeconds']?.toString() ?? '') ?? 0,
      launchId: map['launchId']?.toString() ?? '',
    );
  }
}

class GodotGameBridge {
  GodotGameBridge._();

  static const MethodChannel _channel = MethodChannel('gapino/godot');
  static Completer<GodotGameResult>? _activeResult;
  static String? _activeLaunchId;
  static Future<void> Function(String action)? _uiActionHandler;

  /// Installs the allowlisted app-shell callback without changing game-result
  /// validation. The same channel handler remains active during game sessions.
  static void configureUiActions(
    Future<void> Function(String action) handler,
  ) {
    _uiActionHandler = handler;
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  static Future<GodotGameResult> launchGame({
    required String gameCode,
    required int stage,
    required String ownerId,
    ValueChanged<int>? onScore,
  }) async {
    if (!const {'speed_race', 'mystery_case'}.contains(gameCode) ||
        stage < 1 ||
        stage > 4) {
      throw ArgumentError('بازی یا مرحله انتخاب‌شده معتبر نیست.');
    }
    if (_activeResult != null) {
      throw StateError('یک بازی دیگر در حال اجراست.');
    }
    final currentOwnerId =
        ApiService.instance.currentUser?['id']?.toString() ?? 'guest';
    if (currentOwnerId != ownerId) {
      throw StateError('حساب کاربری تغییر کرده است؛ مرحله را دوباره انتخاب کنید.');
    }

    final launchId =
        DateTime.now().microsecondsSinceEpoch.toString() + '-gapino';
    final completer = Completer<GodotGameResult>();
    _activeResult = completer;
    _activeLaunchId = launchId;
    _channel.setMethodCallHandler(_handleNativeCall);

    try {
      final launched = await _channel.invokeMethod<bool>('launchGame', {
        'gameCode': gameCode,
        'stage': stage,
        'ownerId': ownerId,
        'launchId': launchId,
      });
      if (launched != true) {
        throw PlatformException(
          code: 'GODOT_LAUNCH_REJECTED',
          message: 'اجرای بازی سه‌بعدی تأیید نشد.',
        );
      }

      final result = await completer.future.timeout(
        const Duration(minutes: 45),
        onTimeout: () => throw TimeoutException('زمان اجرای بازی پایان یافت.'),
      );
      if (result.status != 'exited' &&
          (result.launchId != launchId ||
              result.gameCode != gameCode ||
              result.stage != stage)) {
        throw StateError('پاسخ بازی با نشست فعال مطابقت ندارد.');
      }
      final ownerAfterGame =
          ApiService.instance.currentUser?['id']?.toString() ?? 'guest';
      if (ownerAfterGame != ownerId) {
        throw StateError('حساب کاربری هنگام اجرای بازی تغییر کرده است؛ نتیجه ثبت نشد.');
      }
      if (result.status == 'completed') {
        onScore?.call(result.score);
      }
      return result;
    } finally {
      _activeResult = null;
      _activeLaunchId = null;
      try {
        await _channel.invokeMethod<void>('closeGame');
      } catch (_) {
        // A back press may already have removed the Godot fragment.
      }
    }
  }

  static Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'uiAction') {
      final action = call.arguments?.toString() ?? '';
      const allowed = {
        'messages',
        'games',
        'gold',
        'profile',
        'revenue',
        'dashboard',
        'daily_challenge',
        'knowledge',
        'about',
      };
      if (!allowed.contains(action)) {
        throw PlatformException(
          code: 'UI_ACTION_REJECTED',
          message: 'فرمان رابط کاربری مجاز نیست.',
        );
      }
      await _uiActionHandler?.call(action);
      return null;
    }

    final completer = _activeResult;
    if (completer == null || completer.isCompleted) return null;

    if (call.method == 'gameExited') {
      completer.complete(GodotGameResult(
        gameCode: '',
        stage: 0,
        score: 0,
        status: 'exited',
        durationSeconds: 0,
        launchId: _activeLaunchId ?? '',
      ));
      return null;
    }

    if (call.method == 'gameBridgeError') {
      completer.completeError(
        PlatformException(
          code: 'GODOT_RUNTIME_ERROR',
          message: call.arguments?.toString() ?? 'خطای ارتباط با بازی',
        ),
      );
      return null;
    }

    if (call.method == 'gameResult') {
      try {
        final raw = call.arguments?.toString() ?? '';
        final decoded = jsonDecode(raw);
        if (decoded is! Map) {
          throw const FormatException('پاسخ بازی ساختار معتبری ندارد.');
        }
        final result = GodotGameResult.fromMap(
          Map<String, dynamic>.from(decoded),
        );
        final validGame =
            const {'speed_race', 'mystery_case'}.contains(result.gameCode);
        final validStage = result.stage >= 1 && result.stage <= 4;
        final validScore = result.score >= 0;
        final validDuration =
            result.durationSeconds >= 0 && result.durationSeconds <= 2700;
        final validSession = result.launchId == _activeLaunchId;
        if (!validGame ||
            !validStage ||
            !validScore ||
            !validDuration ||
            !validSession ||
            !const {'completed', 'failed'}.contains(result.status)) {
          throw const FormatException(
            'پاسخ بازی ناقص است یا با نشست فعال مطابقت ندارد.',
          );
        }
        completer.complete(result);
      } catch (error, stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      }
      return null;
    }
    return null;
  }
}
