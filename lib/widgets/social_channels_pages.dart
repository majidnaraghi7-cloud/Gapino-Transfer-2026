import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/supabase_social_content_service.dart';
import '../services/supabase_auth_service.dart';
import '../services/supabase_account_service.dart';
import '../services/supabase_media_service.dart';
import '../theme/gapino_theme.dart';
import 'gapino_video_player.dart';

const _socialGold = GapinoPalette.gold;
const _socialPanel = GapinoPalette.panel;

class SocialChannelsPage extends StatefulWidget {
  const SocialChannelsPage({super.key});

  @override
  State<SocialChannelsPage> createState() => _SocialChannelsPageState();
}

class _SocialChannelsPageState extends State<SocialChannelsPage> {
  late final String? _ownerId;
  late Future<List<Map<String, dynamic>>> _channels;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _ownerId = SupabaseAuthService.instance.currentUser?.id;
    _reload();
  }

  void _reload() {
    _channels = SupabaseSocialContentService.instance.listChannels();
  }

  Future<void> _createChannel() async {
    final name = TextEditingController();
    final slug = TextEditingController();
    final description = TextEditingController();
    String visibility = 'public';
    try {
      final values = await showDialog<Map<String, String>>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: _socialPanel,
            title: const Text('ساخت کانال'),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: name, maxLength: 80,
                  decoration: const InputDecoration(labelText: 'نام کانال')),
                TextField(controller: slug, maxLength: 32,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'شناسه انگلیسی کانال')),
                TextField(controller: description, maxLength: 1000, maxLines: 3,
                  decoration: const InputDecoration(labelText: 'توضیحات')),
                DropdownButtonFormField<String>(
                  initialValue: visibility,
                  decoration: const InputDecoration(labelText: 'دسترسی'),
                  items: const [
                    DropdownMenuItem(value: 'public', child: Text('عمومی')),
                    DropdownMenuItem(value: 'private', child: Text('خصوصی')),
                  ],
                  onChanged: (value) {
                    if (value != null) setDialogState(() => visibility = value);
                  },
                ),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context),
                child: const Text('انصراف')),
              FilledButton(onPressed: () => Navigator.pop(context, {
                'name': name.text,
                'slug': slug.text,
                'description': description.text,
                'visibility': visibility,
              }), child: const Text('ایجاد')),
            ],
          ),
        ),
      );
      if (values == null || !mounted) return;
      setState(() => _creating = true);
      await SupabaseSocialContentService.instance.createChannel(
        name: values['name'] ?? '',
        slug: values['slug'] ?? '',
        description: values['description'] ?? '',
        visibility: values['visibility'] ?? 'public',
      );
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('کانال ایجاد شد.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      name.dispose();
      slug.dispose();
      description.dispose();
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _join(String id) async {
    try {
      await SupabaseSocialContentService.instance.joinPublicChannel(id);
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _invite(String channelId) async {
    final controller = TextEditingController();
    try {
      final username = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: _socialPanel,
          title: const Text('دعوت عضو به کانال'),
          content: TextField(
            controller: controller,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'نام کاربری'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context),
              child: const Text('انصراف')),
            FilledButton(onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('ارسال دعوت')),
          ],
        ),
      );
      if (username == null) return;
      await SupabaseSocialContentService.instance
          .inviteChannelMemberByUsername(channelId, username);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('دعوت کانال ارسال شد.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      controller.dispose();
    }
  }


  Future<void> _leave(String channelId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _socialPanel,
        title: const Text('خروج از کانال'),
        content: const Text('پس از خروج، دسترسی اعضا به محتوای خصوصی کانال را نخواهید داشت.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('خروج')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await SupabaseSocialContentService.instance.leaveChannel(channelId);
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _manageMembers(String channelId) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: _socialPanel,
          title: const Text('مدیریت اعضای کانال'),
          content: SizedBox(
            width: double.maxFinite,
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: SupabaseSocialContentService.instance.listChannelMembers(channelId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SizedBox(height: 100, child: Center(child: CircularProgressIndicator()));
                }
                if (snapshot.hasError) return const Text('دریافت اعضا ممکن نیست.');
                final members = snapshot.data ?? const <Map<String, dynamic>>[];
                if (members.isEmpty) return const Text('عضوی وجود ندارد.');
                return ListView.builder(
                  shrinkWrap: true,
                  itemCount: members.length,
                  itemBuilder: (context, index) {
                    final member = members[index];
                    final memberId = member['user_id']?.toString() ?? '';
                    final profile = member['profiles'] is Map
                        ? Map<String, dynamic>.from(member['profiles'] as Map)
                        : const <String, dynamic>{};
                    final isOwner = member['role'] == 'owner';
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(profile['display_name']?.toString() ?? 'کاربر'),
                      subtitle: Text('${member['role']} • ${member['status']}'),
                      trailing: memberId == _ownerId || isOwner
                          ? const Icon(Icons.verified_user_outlined, color: _socialGold)
                          : PopupMenuButton<String>(
                              onSelected: (action) async {
                                try {
                                  if (action == 'remove') {
                                    await SupabaseSocialContentService.instance.removeChannelMember(
                                      channelId: channelId, memberId: memberId,
                                    );
                                  } else if (action.startsWith('role:')) {
                                    await SupabaseSocialContentService.instance.updateChannelMember(
                                      channelId: channelId, memberId: memberId,
                                      role: action.substring(5),
                                    );
                                  } else if (action.startsWith('status:')) {
                                    await SupabaseSocialContentService.instance.updateChannelMember(
                                      channelId: channelId, memberId: memberId,
                                      status: action.substring(7),
                                    );
                                  }
                                  setDialogState(() {});
                                } catch (error) {
                                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
                                  );
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'role:subscriber', child: Text('نقش عضو عادی')),
                                PopupMenuItem(value: 'role:moderator', child: Text('ارتقا به ناظر')),
                                PopupMenuItem(value: 'role:admin', child: Text('ارتقا به مدیر')),
                                PopupMenuItem(value: 'status:active', child: Text('فعال‌سازی')),
                                PopupMenuItem(value: 'status:muted', child: Text('محدودکردن ارسال')),
                                PopupMenuItem(value: 'status:banned', child: Text('مسدودکردن عضو')),
                                PopupMenuItem(value: 'remove', child: Text('حذف از کانال')),
                              ],
                            ),
                    );
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('بستن')),
          ],
        ),
      ),
    );
  }

  Future<void> _reportChannel(String channelId) async {
    if (_ownerId == null || SupabaseAuthService.instance.currentUser?.id != _ownerId) return;
    final reasonController = TextEditingController();
    final detailsController = TextEditingController();
    try {
      final report = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: _socialPanel,
          title: const Text('گزارش کانال'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: reasonController, maxLength: 80,
                decoration: const InputDecoration(labelText: 'دلیل گزارش')),
              TextField(controller: detailsController, maxLength: 1000, maxLines: 3,
                decoration: const InputDecoration(labelText: 'توضیحات تکمیلی (اختیاری)')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext),
              child: const Text('انصراف')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, {
              'reason': reasonController.text,
              'details': detailsController.text,
            }), child: const Text('ارسال گزارش')),
          ],
        ),
      );
      if (report == null || !mounted ||
          SupabaseAuthService.instance.currentUser?.id != _ownerId) return;
      await SupabaseAccountService.instance.submitReport(
        targetType: 'channel',
        targetId: channelId,
        reason: report['reason'] ?? '',
        details: report['details'] ?? '',
      );
      if (mounted && SupabaseAuthService.instance.currentUser?.id == _ownerId) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('گزارش کانال برای بررسی ارسال شد.')),
        );
      }
    } catch (error) {
      if (mounted && SupabaseAuthService.instance.currentUser?.id == _ownerId) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      reasonController.dispose();
      detailsController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(children: [
        const Expanded(child: Text('کانال‌ها',
          style: TextStyle(color: _socialGold, fontSize: 21, fontWeight: FontWeight.w900))),
        IconButton(onPressed: _creating ? null : _createChannel,
          icon: const Icon(Icons.add_circle_outline, color: _socialGold),
          tooltip: 'ساخت کانال'),
      ]),
    ),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _channels,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: TextButton(
              onPressed: () => setState(_reload),
              child: const Text('دریافت کانال‌ها ناموفق بود؛ تلاش دوباره'),
            ));
          }
          final rows = snapshot.data ?? const <Map<String, dynamic>>[];
          if (rows.isEmpty) {
            return const Center(child: Text('هنوز کانالی برای نمایش وجود ندارد.'));
          }
          return RefreshIndicator(
            onRefresh: () async => setState(_reload),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final channel = rows[index];
                final id = channel['id'].toString();
                return Card(
                  color: _socialPanel,
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: ExpansionTile(
                    leading: const Icon(Icons.campaign_outlined, color: _socialGold),
                    title: Text(channel['name']?.toString() ?? 'کانال'),
                    subtitle: Text('@${channel['slug']} • ${channel['visibility'] == 'public' ? 'عمومی' : 'خصوصی'}'),
                    children: [
                      if ((channel['description']?.toString() ?? '').isNotEmpty)
                        Padding(padding: const EdgeInsets.all(12),
                          child: Text(channel['description'].toString())),
                      if (_ownerId != null && channel['owner_id']?.toString() != _ownerId)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => _reportChannel(id),
                            icon: const Icon(Icons.flag_outlined),
                            label: const Text('گزارش کانال'),
                          ),
                        ),
                      FutureBuilder<Map<String, dynamic>?>(
                        future: SupabaseSocialContentService.instance.myChannelMembership(id),
                        builder: (context, membershipSnapshot) {
                          final membership = membershipSnapshot.data;
                          final role = membership?['role']?.toString();
                          final status = membership?['status']?.toString();
                          final isManager = ['owner', 'admin', 'moderator'].contains(role);
                          return Column(children: [
                            if (status == 'invited')
                              TextButton.icon(
                                onPressed: () async {
                                  try {
                                    await SupabaseSocialContentService.instance
                                        .acceptChannelInvitation(id);
                                    if (mounted) setState(_reload);
                                  } catch (error) {
                                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.check_circle_outline),
                                label: const Text('پذیرش دعوت کانال'),
                              ),
                            if (membership == null && channel['visibility'] == 'public' &&
                                !membershipSnapshot.hasError)
                              TextButton.icon(
                                onPressed: () => _join(id),
                                icon: const Icon(Icons.person_add_alt_1),
                                label: const Text('عضویت در کانال'),
                              ),
                            if (membership != null && role != 'owner' && status == 'active')
                              TextButton.icon(
                                onPressed: () => _leave(id),
                                icon: const Icon(Icons.logout),
                                label: const Text('خروج از کانال'),
                              ),

                            if (isManager) ...[
                              TextButton.icon(
                                onPressed: () => _manageMembers(id),
                                icon: const Icon(Icons.manage_accounts_outlined),
                                label: const Text('مدیریت اعضا'),
                              ),
                              TextButton.icon(
                                onPressed: () => _invite(id),
                                icon: const Icon(Icons.person_add_alt),
                                label: const Text('دعوت عضو'),
                              ),
                              TextButton.icon(
                                onPressed: () => _composePost(id),
                                icon: const Icon(Icons.post_add),
                                label: const Text('انتشار پیام کانال'),
                              ),
                            ],
                            FutureBuilder<List<Map<String, dynamic>>>(
                              future: SupabaseSocialContentService.instance.listChannelPosts(id),
                              builder: (context, postSnapshot) {
                                if (postSnapshot.connectionState == ConnectionState.waiting) {
                                  return const Padding(padding: EdgeInsets.all(12),
                                    child: LinearProgressIndicator());
                                }
                                if (postSnapshot.hasError) {
                                  return const Padding(padding: EdgeInsets.all(12),
                                    child: Text('دریافت پیام‌های کانال ممکن نیست.'));
                                }
                                final posts = postSnapshot.data ?? [];
                                if (posts.isEmpty) {
                                  return const Padding(padding: EdgeInsets.all(12),
                                    child: Text('هنوز پیامی در این کانال منتشر نشده است.'));
                                }
                                return Column(children: posts.map((post) => ListTile(
                                  leading: const Icon(Icons.article_outlined, color: _socialGold),
                                  title: Text(post['body']?.toString() ?? ''),
                                  subtitle: Text(post['created_at']?.toString() ?? ''),
                                )).toList());
                              },
                            ),
                          ]);
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    ),
  ]);

  Future<void> _composePost(String channelId) async {
    final controller = TextEditingController();
    try {
      final body = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: _socialPanel,
          title: const Text('پیام کانال'),
          content: TextField(controller: controller, maxLength: 4000,
            minLines: 3, maxLines: 6,
            decoration: const InputDecoration(hintText: 'متن پیام را بنویسید')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context),
              child: const Text('انصراف')),
            FilledButton(onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('انتشار')),
          ],
        ),
      );
      if (body == null) return;
      await SupabaseSocialContentService.instance.publishChannelPost(
        channelId: channelId, body: body,
      );
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      controller.dispose();
    }
  }
}

class StoriesPage extends StatefulWidget {
  const StoriesPage({super.key});

  @override
  State<StoriesPage> createState() => _StoriesPageState();
}

class _StoriesPageState extends State<StoriesPage> {
  late Future<List<Map<String, dynamic>>> _stories;
  bool _publishing = false;
  String _visibility = 'public';
  late final String? _ownerId;

  @override
  void initState() {
    super.initState();
    _ownerId = SupabaseAuthService.instance.currentUser?.id;
    _reload();
  }

  void _reload() {
    _stories = SupabaseSocialContentService.instance.listActiveStories();
  }

  Future<void> _deleteStory(String storyId) async {
    if (_ownerId == null || SupabaseAuthService.instance.currentUser?.id != _ownerId) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _socialPanel,
        title: const Text('حذف استوری'),
        content: const Text('این استوری از فهرست کاربران حذف خواهد شد.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed != true || !mounted ||
        SupabaseAuthService.instance.currentUser?.id != _ownerId) return;
    try {
      await SupabaseSocialContentService.instance.deleteStory(storyId);
      if (!mounted || SupabaseAuthService.instance.currentUser?.id != _ownerId) return;
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('استوری حذف شد.')),
      );
    } catch (error) {
      if (mounted && SupabaseAuthService.instance.currentUser?.id == _ownerId) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _reportStory(String storyId) async {
    if (storyId.isEmpty || _ownerId == null ||
        SupabaseAuthService.instance.currentUser?.id != _ownerId) return;
    final reasonController = TextEditingController();
    final detailsController = TextEditingController();
    try {
      final report = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: _socialPanel,
          title: const Text('گزارش استوری'),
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
      if (report == null || !mounted ||
          SupabaseAuthService.instance.currentUser?.id != _ownerId) return;
      await SupabaseAccountService.instance.submitReport(
        targetType: 'story',
        targetId: storyId,
        reason: report['reason'] ?? '',
        details: report['details'] ?? '',
      );
      if (mounted && SupabaseAuthService.instance.currentUser?.id == _ownerId) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('گزارش استوری برای بررسی ارسال شد.')),
        );
      }
    } catch (error) {
      if (mounted && SupabaseAuthService.instance.currentUser?.id == _ownerId) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      reasonController.dispose();
      detailsController.dispose();
    }
  }

  Future<void> _publish() async {
    final controller = TextEditingController();
    String visibility = _visibility;
    XFile? selectedImage;
    XFile? selectedVideo;
    try {
      final values = await showDialog<Map<String, String>>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: _socialPanel,
            title: const Text('استوری متنی جدید'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: controller, maxLength: 500, maxLines: 4,
                decoration: const InputDecoration(hintText: 'چه چیزی می‌خواهید به اشتراک بگذارید؟')),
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
                  final picked = await ImagePicker().pickVideo(source: ImageSource.gallery, maxDuration: const Duration(minutes: 1));
                  if (picked != null) setDialogState(() { selectedVideo = picked; selectedImage = null; });
                },
                icon: const Icon(Icons.video_library_outlined),
                label: Text(selectedVideo == null ? 'افزودن ویدئو (حداکثر ۱ دقیقه)' : 'تغییر ویدئو'),
              ),
              if (selectedVideo != null) Text('ویدئو انتخاب شد: ${selectedVideo!.name}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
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
            ]),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context),
                child: const Text('انصراف')),
              FilledButton(onPressed: () => Navigator.pop(context, {
                'body': controller.text,
                'visibility': visibility,
              }), child: const Text('انتشار ۲۴ ساعته')),
            ],
          ),
        ),
      );
      if (values == null || !mounted) return;
      setState(() => _publishing = true);
      String? mediaPath;
      if (selectedVideo != null) {
        mediaPath = await SupabaseMediaService.instance.uploadStoryVideo(
          bytes: await selectedVideo!.readAsBytes(), expectedOwnerId: _ownerId!,
        );
      } else if (selectedImage != null) {
        final bytes = await selectedImage!.readAsBytes();
        final mime = selectedImage!.mimeType ?? switch (selectedImage!.name.toLowerCase().split('.').last) {
          'png' => 'image/png',
          'webp' => 'image/webp',
          _ => 'image/jpeg',
        };
        mediaPath = await SupabaseMediaService.instance.uploadStoryImage(
          bytes: bytes, mimeType: mime, expectedOwnerId: _ownerId!,
        );
      }
      await SupabaseSocialContentService.instance.createTextStory(
        body: values['body'] ?? '',
        visibility: values['visibility'] ?? 'public',
        mediaPath: mediaPath,
      );
      if (!mounted) return;
      setState(() {
        _visibility = values['visibility'] ?? 'public';
        _reload();
      });
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      controller.dispose();
      if (mounted) setState(() => _publishing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(children: [
        const Expanded(child: Text('استوری‌ها',
          style: TextStyle(color: _socialGold, fontSize: 21, fontWeight: FontWeight.w900))),
        IconButton(onPressed: _publishing ? null : _publish,
          icon: const Icon(Icons.add_circle_outline, color: _socialGold),
          tooltip: 'استوری جدید'),
      ]),
    ),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _stories,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: TextButton(
              onPressed: () => setState(_reload),
              child: const Text('دریافت استوری‌ها ناموفق بود؛ تلاش دوباره'),
            ));
          }
          final rows = snapshot.data ?? const <Map<String, dynamic>>[];
          if (rows.isEmpty) {
            return const Center(child: Text('استوری فعالی وجود ندارد.'));
          }
          return RefreshIndicator(
            onRefresh: () async => setState(_reload),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final story = rows[index];
                return Card(
                  color: _socialPanel,
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: GapinoPalette.particle,
                      child: Icon(Icons.auto_awesome, color: _socialGold),
                    ),
                    title: Text(story['body']?.toString().isNotEmpty == true ? story['body'].toString() : 'استوری تصویری'),
                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('انقضا: ${story['expires_at']}'),
                      if ((story['media_path']?.toString() ?? '').isNotEmpty)
                        FutureBuilder<String>(
                          future: SupabaseMediaService.instance.createStoryImageUrl(story['media_path'].toString()),
                          builder: (context, mediaSnapshot) => mediaSnapshot.hasData
                              ? Padding(padding: const EdgeInsets.only(top: 8), child: story['media_path'].toString().toLowerCase().endsWith('.mp4')
                                  ? GapinoVideoPlayer(url: mediaSnapshot.data!, height: 180)
                                  : ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.network(mediaSnapshot.data!, height: 180, width: double.infinity, fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => const Text('نمایش تصویر ممکن نیست.')),
                                    ))
                              : const LinearProgressIndicator(),
                        ),
                    ]),
                    trailing: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        story['media_path'] == null
                            ? const Icon(Icons.text_fields, color: _socialGold)
                            : const Icon(Icons.perm_media, color: _socialGold),
                        if (_ownerId != null && story['author_id']?.toString() == _ownerId)
                          IconButton(
                            tooltip: 'حذف استوری من',
                            onPressed: () => _deleteStory(story['id']?.toString() ?? ''),
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                          )
                        else
                          IconButton(
                            tooltip: 'گزارش استوری',
                            onPressed: () => _reportStory(story['id']?.toString() ?? ''),
                            icon: const Icon(Icons.flag_outlined, color: Colors.white70),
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
  ]);
}
