import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../api_service.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;
  RealtimeChannel? _channel;
  StreamSubscription<AuthState>? _authSubscription;
  String? _activeUserId;

  @override
  void initState() {
    super.initState();
    _activeUserId = Supabase.instance.client.auth.currentUser?.id;
    _load();
    _subscribe();
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen(
      (state) {
        final nextUserId = state.session?.user.id;
        if (nextUserId == _activeUserId) return;
        _activeUserId = nextUserId;
        if (mounted) {
          setState(() {
            _items = [];
            _error = null;
            _loading = nextUserId != null;
          });
        }
        _subscribe();
        if (nextUserId != null) unawaited(_load());
      },
    );
  }

  Future<void> _load() async {
    final requestedUserId = Supabase.instance.client.auth.currentUser?.id;
    if (requestedUserId == null) {
      if (!mounted) return;
      setState(() {
        _items = [];
        _loading = false;
        _error = null;
      });
      return;
    }
    try {
      final rows = await ApiService.instance.fetchNotifications(limit: 100);
      if (!mounted ||
          Supabase.instance.client.auth.currentUser?.id != requestedUserId) {
        return;
      }
      setState(() {
        _items = rows;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted ||
          Supabase.instance.client.auth.currentUser?.id != requestedUserId) {
        return;
      }
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _subscribe() {
    final oldChannel = _channel;
    _channel = null;
    if (oldChannel != null) {
      unawaited(Supabase.instance.client.removeChannel(oldChannel));
    }
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;
    _channel = Supabase.instance.client
        .channel('gapino-notifications-' + userId)
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) {
            if (mounted &&
                Supabase.instance.client.auth.currentUser?.id == userId) {
              unawaited(_load());
            }
          },
        )
        .subscribe();
  }

  Future<void> _markRead(String id) async {
    final requestedUserId = Supabase.instance.client.auth.currentUser?.id;
    if (requestedUserId == null) return;
    try {
      await ApiService.instance.markNotificationRead(id);
      if (!mounted ||
          Supabase.instance.client.auth.currentUser?.id != requestedUserId) {
        return;
      }
      setState(() {
        final index = _items.indexWhere((item) => item['id']?.toString() == id);
        if (index >= 0) {
          _items[index] = {
            ..._items[index],
            'read_at': DateTime.now().toUtc().toIso8601String(),
          };
        }
      });
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.toString().replaceFirst('Exception: ', '')),
      ));
    }
  }

  String _dateLabel(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '';
    final local = date.toLocal();
    return '${local.year}/${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')}  ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    final channel = _channel;
    if (channel != null) {
      unawaited(() async {
        await Supabase.instance.client.removeChannel(channel);
      }());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unread = _items.where((item) => item['read_at'] == null).length;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('اعلان‌های گپینو'),
            Text(
              unread == 0 ? 'همهٔ اعلان‌ها خوانده شده‌اند' : '$unread اعلان خوانده‌نشده',
              style: const TextStyle(fontSize: 10, color: Colors.white60),
            ),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, textAlign: TextAlign.center))
              : _items.isEmpty
                  ? const Center(
                      child: Text(
                        'هنوز اعلانی دریافت نکرده‌ای.',
                        style: TextStyle(color: Colors.white60),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final item = _items[index];
                          final isUnread = item['read_at'] == null;
                          final id = item['id']?.toString() ?? '';
                          return Material(
                            color: isUnread
                                ? const Color(0xFF332719)
                                : const Color(0xFF1D191C),
                            borderRadius: BorderRadius.circular(14),
                            child: ListTile(
                              onTap: isUnread && id.isNotEmpty
                                  ? () => _markRead(id)
                                  : null,
                              leading: Icon(
                                item['kind'] == 'message'
                                    ? Icons.chat_bubble_outline
                                    : item['kind']?.toString().startsWith('follow') == true ||
                                            item['kind'] == 'new_follower'
                                        ? Icons.people_outline
                                        : Icons.notifications_none,
                                color: isUnread
                                    ? const Color(0xFFD6AD55)
                                    : Colors.white54,
                              ),
                              title: Text(
                                item['title']?.toString() ?? 'اعلان جدید',
                                style: TextStyle(
                                  fontWeight: isUnread
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                              subtitle: Text(
                                item['body']?.toString() ?? '',
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: Text(
                                _dateLabel(item['created_at']),
                                style: const TextStyle(
                                  color: Colors.white38,
                                  fontSize: 9,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
