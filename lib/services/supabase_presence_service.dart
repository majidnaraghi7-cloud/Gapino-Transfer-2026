import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_bootstrap.dart';

/// Tracks authenticated users on one private, globally scoped Presence topic.
/// Only user UUIDs and a timestamp are published; no profile or message data.
class SupabasePresenceService {
  SupabasePresenceService._();

  static final SupabasePresenceService instance = SupabasePresenceService._();

  final StreamController<Set<String>> _controller =
      StreamController<Set<String>>.broadcast();

  RealtimeChannel? _channel;
  String? _ownerId;
  Set<String> _onlineUserIds = <String>{};

  SupabaseClient get _client => SupabaseBootstrap.client;

  Set<String> get currentOnlineUserIds => Set<String>.unmodifiable(_onlineUserIds);

  Stream<Set<String>> get onlineUserIds async* {
    yield currentOnlineUserIds;
    yield* _controller.stream;
  }

  Future<void> startForCurrentUser() async {
    final ownerId = _client.auth.currentUser?.id;
    if (ownerId == null) {
      await stop();
      return;
    }
    if (_ownerId == ownerId && _channel != null) return;

    await stop();
    _ownerId = ownerId;
    final channel = _client.channel(
      'presence:global',
      opts: const RealtimeChannelConfig(private: true),
    );
    _channel = channel;

    channel.onPresenceSync((_) {
      if (_client.auth.currentUser?.id != ownerId || _ownerId != ownerId) return;
      final next = <String>{};
      final dynamic state = channel.presenceState();
      if (state is Map) {
        for (final dynamic entries in state.values) {
          if (entries is! Iterable) continue;
          for (final dynamic presence in entries) {
            final dynamic payload = presence.payload;
            if (payload is Map) {
              final id = payload['user_id']?.toString();
              if (id != null && id.isNotEmpty) next.add(id);
            }
          }
        }
      }
      _onlineUserIds = next;
      _controller.add(currentOnlineUserIds);
    }).subscribe((status, error) async {
      if (status != RealtimeSubscribeStatus.subscribed ||
          _client.auth.currentUser?.id != ownerId ||
          _ownerId != ownerId) {
        return;
      }
      await channel.track({
        'user_id': ownerId,
        'online_at': DateTime.now().toUtc().toIso8601String(),
      });
    });
  }

  Future<void> stop() async {
    final channel = _channel;
    _channel = null;
    _ownerId = null;
    _onlineUserIds = <String>{};
    _controller.add(currentOnlineUserIds);
    if (channel != null) {
      await channel.untrack();
      await channel.unsubscribe();
    }
  }
}
