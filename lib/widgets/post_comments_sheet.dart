import 'package:flutter/material.dart';

import '../services/supabase_auth_service.dart';
import '../services/supabase_feed_service.dart';

class PostCommentsSheet extends StatefulWidget {
  const PostCommentsSheet({super.key, required this.postId});
  final String postId;

  @override
  State<PostCommentsSheet> createState() => _PostCommentsSheetState();
}

class _PostCommentsSheetState extends State<PostCommentsSheet> {
  final _controller = TextEditingController();
  late final String? _ownerId;
  late Future<List<Map<String, dynamic>>> _comments;
  bool _sending = false;

  bool get _valid => mounted && _ownerId != null &&
      SupabaseAuthService.instance.currentUser?.id == _ownerId;

  @override
  void initState() {
    super.initState();
    _ownerId = SupabaseAuthService.instance.currentUser?.id;
    _reload();
  }

  void _reload() {
    _comments = SupabaseFeedService.instance.listPostComments(widget.postId);
  }

  Future<void> _send() async {
    if (!_valid || _sending || _controller.text.trim().isEmpty) return;
    setState(() => _sending = true);
    try {
      await SupabaseFeedService.instance.addPostComment(
        postId: widget.postId, body: _controller.text,
      );
      if (!_valid) return;
      _controller.clear();
      setState(_reload);
    } catch (error) {
      if (_valid) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _delete(String id) async {
    try {
      await SupabaseFeedService.instance.deleteMyPostComment(id);
      if (_valid) setState(_reload);
    } catch (error) {
      if (_valid) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.only(
        left: 16, right: 16, top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('دیدگاه‌ها', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Flexible(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _comments,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) return TextButton(
                  onPressed: () => setState(_reload),
                  child: const Text('بارگذاری دیدگاه‌ها ناموفق بود؛ تلاش دوباره'),
                );
                final rows = snapshot.data ?? const <Map<String, dynamic>>[];
                if (rows.isEmpty) return const Padding(
                  padding: EdgeInsets.all(24), child: Text('هنوز دیدگاهی ثبت نشده است.'),
                );
                return ListView.builder(
                  shrinkWrap: true,
                  itemCount: rows.length,
                  itemBuilder: (context, index) {
                    final row = rows[index];
                    final profile = row['profiles'] is Map
                        ? Map<String, dynamic>.from(row['profiles'] as Map)
                        : const <String, dynamic>{};
                    final authorId = row['author_id']?.toString();
                    return ListTile(
                      title: Text(profile['display_name']?.toString() ?? 'کاربر گپینو'),
                      subtitle: Text(row['body']?.toString() ?? ''),
                      trailing: authorId == _ownerId
                          ? IconButton(
                              tooltip: 'حذف دیدگاه',
                              onPressed: () => _delete(row['id'].toString()),
                              icon: const Icon(Icons.delete_outline),
                            )
                          : null,
                    );
                  },
                );
              },
            ),
          ),
          Row(children: [
            Expanded(child: TextField(
              controller: _controller, maxLength: 2000, minLines: 1, maxLines: 3,
              decoration: const InputDecoration(hintText: 'دیدگاه خود را بنویسید'),
            )),
            IconButton(
              onPressed: _sending ? null : _send,
              icon: _sending ? const CircularProgressIndicator() : const Icon(Icons.send),
            ),
          ]),
        ],
      ),
    ),
  );
}
