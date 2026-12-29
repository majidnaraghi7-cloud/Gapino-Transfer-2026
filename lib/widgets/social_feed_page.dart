import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/supabase_auth_service.dart';
import '../services/supabase_feed_service.dart';
import '../services/supabase_account_service.dart';
import '../services/supabase_media_service.dart';
import '../theme/gapino_theme.dart';
import 'post_comments_sheet.dart';
import 'gapino_video_player.dart';

const _feedGold = GapinoPalette.gold;
const _feedPanel = GapinoPalette.panel;

class SocialFeedPage extends StatefulWidget {
  const SocialFeedPage({super.key});

  @override
  State<SocialFeedPage> createState() => _SocialFeedPageState();
}

class _SocialFeedPageState extends State<SocialFeedPage> {
  late final String? _ownerId;
  late Future<List<Map<String, dynamic>>> _posts;
  bool _creating = false;
  final Set<String> _busyPostIds = <String>{};
  final Set<String> _busyFollowIds = <String>{};

  bool get _isCurrentAccount =>
      mounted &&
      _ownerId != null &&
      SupabaseAuthService.instance.currentUser?.id == _ownerId;

  @override
  void initState() {
    super.initState();
    _ownerId = SupabaseAuthService.instance.currentUser?.id;
    _reload();
  }

  void _reload() {
    _posts = SupabaseFeedService.instance.listFeedPosts();
  }

  Future<void> _composePost() async {
    if (!_isCurrentAccount || _creating) return;
    final controller = TextEditingController();
    var visibility = 'public';
    XFile? selectedImage;
    XFile? selectedVideo;
    try {
      final draft = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: _feedPanel,
            title: const Text('نوشته جدید'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: controller,
                    maxLength: 4000,
                    minLines: 3,
                    maxLines: 7,
                    decoration: const InputDecoration(
                      hintText: 'چه چیزی می‌خواهید با دیگران به اشتراک بگذارید؟',
                    ),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: visibility,
                    decoration: const InputDecoration(labelText: 'مخاطبان'),
                    items: const [
                      DropdownMenuItem(value: 'public', child: Text('عمومی')),
                      DropdownMenuItem(value: 'followers', child: Text('دنبال‌کنندگان')),
                    ],
                    onChanged: (value) {
                      if (value != null) setDialogState(() => visibility = value);
                    },
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 88);
                      if (picked != null) setDialogState(() { selectedImage = picked; selectedVideo = null; });
                    },
                    icon: const Icon(Icons.image_outlined),
                    label: Text(selectedImage == null ? 'افزودن تصویر' : 'تغییر تصویر'),
                  ),
                  if (selectedImage != null) Text('تصویر انتخاب شد: ${selectedImage!.name}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await ImagePicker().pickVideo(source: ImageSource.gallery, maxDuration: const Duration(minutes: 2));
                      if (picked != null) setDialogState(() { selectedVideo = picked; selectedImage = null; });
                    },
                    icon: const Icon(Icons.video_library_outlined),
                    label: Text(selectedVideo == null ? 'افزودن ویدئو (حداکثر ۲ دقیقه)' : 'تغییر ویدئو'),
                  ),
                  if (selectedVideo != null) Text('ویدئو انتخاب شد: ${selectedVideo!.name}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                  const Text(
                    'می‌توانید متن، تصویر یا ویدئوی کوتاه منتشر کنید و زیر نوشته‌ها دیدگاه بگذارید.',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('انصراف'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, {
                  'body': controller.text,
                  'visibility': visibility,
                }),
                child: const Text('انتشار'),
              ),
            ],
          ),
        ),
      );
      if (draft == null || !_isCurrentAccount) return;
      setState(() => _creating = true);
      String? mediaPath;
      if (selectedVideo != null) {
        mediaPath = await SupabaseMediaService.instance.uploadPostVideo(
          bytes: await selectedVideo!.readAsBytes(), expectedOwnerId: _ownerId!,
        );
      } else if (selectedImage != null) {
        final bytes = await selectedImage!.readAsBytes();
        final mime = selectedImage!.mimeType ?? switch (selectedImage!.name.toLowerCase().split('.').last) {
          'png' => 'image/png',
          'webp' => 'image/webp',
          _ => 'image/jpeg',
        };
        mediaPath = await SupabaseMediaService.instance.uploadPostImage(
          bytes: bytes, mimeType: mime, expectedOwnerId: _ownerId!,
        );
      }
      await SupabaseFeedService.instance.createTextPost(
        body: draft['body'] ?? '',
        visibility: draft['visibility'] ?? 'public',
        mediaPath: mediaPath,
      );
      if (!_isCurrentAccount) return;
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('نوشته منتشر شد.')),
      );
    } catch (error) {
      if (_isCurrentAccount) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      controller.dispose();
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _toggleLike(String postId) async {
    if (!_isCurrentAccount || postId.isEmpty || _busyPostIds.contains(postId)) return;
    setState(() => _busyPostIds.add(postId));
    try {
      await SupabaseFeedService.instance.toggleLike(postId);
      if (_isCurrentAccount) setState(_reload);
    } catch (error) {
      if (_isCurrentAccount) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _busyPostIds.remove(postId));
    }
  }

  Future<void> _toggleFollow(String userId, bool isFollowing) async {
    if (!_isCurrentAccount || userId.isEmpty || _busyFollowIds.contains(userId)) return;
    setState(() => _busyFollowIds.add(userId));
    try {
      if (isFollowing) {
        await SupabaseFeedService.instance.unfollowUser(userId);
      } else {
        await SupabaseFeedService.instance.followPublicUser(userId);
      }
      if (_isCurrentAccount) setState(_reload);
    } catch (error) {
      if (_isCurrentAccount) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _busyFollowIds.remove(userId));
    }
  }

  Future<void> _reportPost(String postId) async {
    if (!_isCurrentAccount || postId.isEmpty) return;
    final reasonController = TextEditingController();
    final detailsController = TextEditingController();
    try {
      final report = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: _feedPanel,
          title: const Text('گزارش نوشته'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: reasonController,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'دلیل گزارش'),
              ),
              TextField(
                controller: detailsController,
                maxLength: 1000,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'توضیحات تکمیلی (اختیاری)'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, {
                'reason': reasonController.text,
                'details': detailsController.text,
              }),
              child: const Text('ارسال گزارش'),
            ),
          ],
        ),
      );
      if (report == null || !_isCurrentAccount) return;
      await SupabaseAccountService.instance.submitReport(
        targetType: 'post',
        targetId: postId,
        reason: report['reason'] ?? '',
        details: report['details'] ?? '',
      );
      if (_isCurrentAccount) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('گزارش نوشته برای بررسی ارسال شد.')),
        );
      }
    } catch (error) {
      if (_isCurrentAccount) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      reasonController.dispose();
      detailsController.dispose();
    }
  }

  Future<void> _deletePost(String postId) async {
    if (!_isCurrentAccount || postId.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _feedPanel,
        title: const Text('حذف نوشته'),
        content: const Text('این نوشته از خوراک کاربران حذف خواهد شد.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true || !_isCurrentAccount) return;
    try {
      await SupabaseFeedService.instance.deleteMyPost(postId);
      if (_isCurrentAccount) setState(_reload);
    } catch (error) {
      if (_isCurrentAccount) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(
          children: [
            const Expanded(
              child: Text(
                'خوراک گپینو',
                style: TextStyle(color: _feedGold, fontSize: 21, fontWeight: FontWeight.w900),
              ),
            ),
            IconButton(
              onPressed: _creating || !_isCurrentAccount ? null : _composePost,
              icon: const Icon(Icons.add_circle_outline, color: _feedGold),
              tooltip: 'نوشته جدید',
            ),
          ],
        ),
      ),
      Expanded(
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _posts,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: () => setState(_reload),
                  child: const Text('دریافت نوشته‌ها ناموفق بود؛ تلاش دوباره'),
                ),
              );
            }
            final rows = snapshot.data ?? const <Map<String, dynamic>>[];
            if (rows.isEmpty) {
              return RefreshIndicator(
                onRefresh: () async => setState(_reload),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 110),
                    Center(child: Text('هنوز نوشته‌ای برای نمایش وجود ندارد.')),
                  ],
                ),
              );
            }
            return RefreshIndicator(
              onRefresh: () async => setState(_reload),
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: rows.length,
                itemBuilder: (context, index) {
                  final post = rows[index];
                  final id = post['id']?.toString() ?? '';
                  final authorId = post['author_id']?.toString();
                  final profile = post['profiles'] is Map
                      ? Map<String, dynamic>.from(post['profiles'] as Map)
                      : const <String, dynamic>{};
                  final name = profile['display_name']?.toString() ?? 'کاربر گپینو';
                  final username = profile['username']?.toString();
                  final likes = post['post_likes'] is List
                      ? (post['post_likes'] as List)
                      : const [];
                  final liked = likes.any(
                    (item) => item is Map && item['user_id']?.toString() == _ownerId,
                  );
                  final busy = _busyPostIds.contains(id);
                  final created = DateTime.tryParse(post['created_at']?.toString() ?? '');
                  final dateLabel = created == null
                      ? ''
                      : created.toLocal().toString().substring(0, 16);
                  return Card(
                    color: _feedPanel,
                    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const CircleAvatar(
                                backgroundColor: GapinoPalette.particle,
                                child: Icon(Icons.person, color: _feedGold),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                                    Text(
                                      username == null || username.isEmpty ? dateLabel : '@$username • $dateLabel',
                                      style: const TextStyle(color: Colors.white54, fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                              if (authorId != _ownerId && profile['visibility'] == 'public')
                                TextButton(
                                  onPressed: _busyFollowIds.contains(authorId)
                                      ? null
                                      : () => _toggleFollow(authorId ?? '', post['is_following_author'] == true),
                                  child: Text(
                                    _busyFollowIds.contains(authorId)
                                        ? '...'
                                        : post['is_following_author'] == true
                                            ? 'لغو دنبال‌کردن'
                                            : 'دنبال‌کردن',
                                  ),
                                ),
                              if (authorId == _ownerId)
                                IconButton(
                                  tooltip: 'حذف نوشته من',
                                  onPressed: () => _deletePost(id),
                                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                )
                              else
                                IconButton(
                                  tooltip: 'گزارش نوشته',
                                  onPressed: () => _reportPost(id),
                                  icon: const Icon(Icons.flag_outlined, color: Colors.white70),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if ((post['body']?.toString() ?? '').isNotEmpty)
                            SelectableText(post['body']?.toString() ?? ''),
                          if ((post['media_path']?.toString() ?? '').isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: FutureBuilder<String>(
                                future: SupabaseMediaService.instance.createPostImageUrl(post['media_path'].toString()),
                                builder: (context, mediaSnapshot) => mediaSnapshot.hasData
                                    ? (post['media_path'].toString().toLowerCase().endsWith('.mp4')
                                        ? GapinoVideoPlayer(url: mediaSnapshot.data!)
                                        : ClipRRect(
                                            borderRadius: BorderRadius.circular(12),
                                            child: Image.network(mediaSnapshot.data!, fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) => const Text('نمایش تصویر ممکن نیست.')),
                                          ))
                                    : const LinearProgressIndicator(),
                              ),
                            ),
                          const Divider(color: Colors.white12, height: 22),
                          Row(
                            children: [
                              IconButton(
                                onPressed: busy ? null : () => _toggleLike(id),
                                icon: Icon(
                                  liked ? Icons.favorite : Icons.favorite_border,
                                  color: liked ? Colors.redAccent : _feedGold,
                                ),
                              ),
                              Text(likes.length.toString() + ' پسند'),
                              IconButton(
                                tooltip: 'دیدگاه‌ها',
                                onPressed: post['comments_enabled'] == false ? null : () => showModalBottomSheet<void>(
                                  context: context, isScrollControlled: true,
                                  builder: (_) => PostCommentsSheet(postId: id),
                                ),
                                icon: const Icon(Icons.mode_comment_outlined, color: _feedGold),
                              ),
                              const Spacer(),
                              Text(
                                post['visibility'] == 'followers' ? 'دنبال‌کنندگان' : 'عمومی',
                                style: const TextStyle(color: Colors.white54, fontSize: 11),
                              ),
                            ],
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
