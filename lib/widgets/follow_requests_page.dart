import 'package:flutter/material.dart';

import '../services/supabase_auth_service.dart';
import '../services/supabase_feed_service.dart';

class FollowRequestsPage extends StatefulWidget {
  const FollowRequestsPage({super.key});

  @override
  State<FollowRequestsPage> createState() => _FollowRequestsPageState();
}

class _FollowRequestsPageState extends State<FollowRequestsPage> {
  late final String? _ownerId;
  late Future<List<Map<String, dynamic>>> _requests;
  final Set<String> _busy = <String>{};

  bool get _validSession => mounted &&
      _ownerId != null &&
      SupabaseAuthService.instance.currentUser?.id == _ownerId;

  @override
  void initState() {
    super.initState();
    _ownerId = SupabaseAuthService.instance.currentUser?.id;
    _reload();
  }

  void _reload() {
    _requests = SupabaseFeedService.instance.listIncomingFollowRequests();
  }

  Future<void> _respond(String followerId, bool accept) async {
    if (!_validSession || _busy.contains(followerId)) return;
    setState(() => _busy.add(followerId));
    try {
      await SupabaseFeedService.instance.respondToFollowRequest(
        followerId: followerId,
        accept: accept,
      );
      if (_validSession) {
        setState(_reload);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(accept ? 'درخواست دنبال‌کردن پذیرفته شد.' : 'درخواست رد شد.'),
        ));
      }
    } catch (error) {
      if (_validSession) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ));
      }
    } finally {
      if (mounted) setState(() => _busy.remove(followerId));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Padding(
        padding: EdgeInsets.all(16),
        child: Align(
          alignment: Alignment.centerRight,
          child: Text('درخواست‌های دنبال‌کردن',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        ),
      ),
      Expanded(
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _requests,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: TextButton(
                onPressed: () => setState(_reload),
                child: const Text('دریافت درخواست‌ها ناموفق بود؛ تلاش دوباره'),
              ));
            }
            final rows = snapshot.data ?? const <Map<String, dynamic>>[];
            if (rows.isEmpty) {
              return const Center(child: Text('درخواست معلقی وجود ندارد.'));
            }
            return RefreshIndicator(
              onRefresh: () async => setState(_reload),
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: rows.length,
                itemBuilder: (context, index) {
                  final row = rows[index];
                  final id = row['follower_id']?.toString() ?? '';
                  final profile = row['profiles'] is Map
                      ? Map<String, dynamic>.from(row['profiles'] as Map)
                      : const <String, dynamic>{};
                  final name = profile['display_name']?.toString() ?? 'کاربر گپینو';
                  final username = profile['username']?.toString();
                  final busy = _busy.contains(id);
                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                      title: Text(name),
                      subtitle: Text(username == null || username.isEmpty ? 'درخواست دنبال‌کردن' : '@$username'),
                      trailing: Wrap(
                        spacing: 2,
                        children: [
                          IconButton(
                            tooltip: 'پذیرفتن',
                            onPressed: busy ? null : () => _respond(id, true),
                            icon: const Icon(Icons.check_circle_outline, color: Colors.green),
                          ),
                          IconButton(
                            tooltip: 'رد کردن',
                            onPressed: busy ? null : () => _respond(id, false),
                            icon: const Icon(Icons.close, color: Colors.redAccent),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    ],
  );
}
