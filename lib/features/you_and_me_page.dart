import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api_service.dart';
import 'real_conversation_page.dart';

const _red = Color(0xFFC8102E);
const _gold = Color(0xFFD6AD55);
const _surface = Color(0xFF1A1416);

class YouAndMePage extends StatefulWidget {
  const YouAndMePage({super.key});

  @override
  State<YouAndMePage> createState() => _YouAndMePageState();
}

class _YouAndMePageState extends State<YouAndMePage> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  final Set<String> _following = {};
  final List<String> _localStories = [];
  final List<Map<String, dynamic>> _remoteStories = [];
  final Map<String, String> _storyIdsByBody = {};
  final List<String> _myStoryIds = [];
  List<Map<String, dynamic>> _followingProfiles = [];
  List<Map<String, dynamic>> _incomingFollowRequests = [];
  Map<String, String> _followStatuses = {};
  String _profileVisibility = 'public';
  bool _discoverableByUsername = false;
  bool _blockingUser = false;
  RealtimeChannel? _socialChannel;
  String? _socialChannelOwner;
  bool _savingFollowChanges = false;
  bool _savingStoryChanges = false;
  bool _savingProfileChanges = false;
  String _myDisplayName = 'عضو گپینو';
  String _myBio = 'هنوز توضیحی برای پروفایل ثبت نشده است.';
  bool _profileDetailsLoaded = false;
  bool _profileLoadedFromServer = false;
  bool _profileLoadFailed = false;
  bool _loadingProfileData = false;
  String _liveAudience = 'دنبال‌کنندگان';
  bool _liveCommentsEnabled = false;
  final TextEditingController _lookupPhoneController = TextEditingController();
  Map<String, dynamic>? _foundRemoteUser;
  bool _lookingUpRemoteUser = false;
  bool _submittingUserReport = false;
  bool _openingConversation = false;
  bool _consentToManualLookup = false;

  @override
  void initState() {
    super.initState();
    _loadFollowing();
  }

  Future<void> _subscribeSocialRealtime(String ownerId) async {
    if (_socialChannel != null && _socialChannelOwner == ownerId) return;
    final previous = _socialChannel;
    if (previous != null) {
      await Supabase.instance.client.removeChannel(previous);
    }
    _socialChannelOwner = ownerId;
    void refresh(dynamic _) {
      if (mounted) unawaited(_loadFollowing());
    }
    _socialChannel = Supabase.instance.client
        .channel('gapino-social-' + ownerId)
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'stories',
          callback: refresh,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'follows',
          callback: refresh,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'blocks',
          callback: refresh,
        )
        .subscribe();
  }

  Future<void> _loadFollowing() async {
    if (_loadingProfileData) return;
    _loadingProfileData = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedName = prefs.getString('gapino_profile_display_name') ?? '';
      final savedBio = prefs.getString('gapino_profile_bio') ?? '';
      if (!mounted) return;
      setState(() {
        _myDisplayName = savedName.trim().isEmpty || savedName == 'عضو گپینو'
            ? 'عضو گپینو' : savedName;
        _myBio = savedBio.trim().isEmpty || savedBio == 'هنوز توضیحی برای پروفایل ثبت نشده است.'
            ? 'هنوز توضیحی برای پروفایل ثبت نشده است.' : savedBio;
        _liveAudience = prefs.getString('gapino_live_audience') ?? 'دنبال‌کنندگان';
        if (!const ['همه', 'دنبال‌کنندگان', 'فقط من'].contains(_liveAudience)) {
          _liveAudience = 'دنبال‌کنندگان';
        }
        _liveCommentsEnabled = prefs.getBool('gapino_live_comments') ?? false;
        _profileDetailsLoaded = true;
        _profileLoadFailed = false;
      });
      final api = ApiService.instance;
      if (!api.isLoggedIn || !api.configured) {
        throw Exception('نشست آنلاین در دسترس نیست.');
      }
      final remote = await api.me();
      final followingIds = await api.fetchFollowingIds();
      final followingProfiles = await api.fetchFollowingProfiles();
      final followStatuses = await api.fetchFollowStatuses();
      final incomingRequests = await api.fetchIncomingFollowRequests();
      final stories = await api.fetchStories();
      final ownId = remote['id']?.toString() ?? '';
      if (!mounted) return;
      if (ownId.isNotEmpty) await _subscribeSocialRealtime(ownId);
      final ownStories = stories
          .where((story) => story['author_id']?.toString() == ownId)
          .toList(growable: false);
      final storyBodies = ownStories
          .map((story) => story['body']?.toString() ?? '')
          .where((body) => body.isNotEmpty)
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _myDisplayName = remote['display_name']?.toString().trim().isNotEmpty == true
            ? remote['display_name'].toString()
            : 'عضو گپینو';
        _myBio = remote['bio']?.toString().trim().isNotEmpty == true
            ? remote['bio'].toString()
            : 'هنوز توضیحی برای پروفایل ثبت نشده است.';
        _profileLoadedFromServer = true;
        _following
          ..clear()
          ..addAll(followingIds);
        _followingProfiles = followingProfiles;
        _followStatuses = followStatuses;
        _incomingFollowRequests = incomingRequests;
        _profileVisibility = remote['visibility']?.toString() ?? 'public';
        _discoverableByUsername = remote['discoverable_by_username'] == true;
        _remoteStories
          ..clear()
          ..addAll(stories);
        _localStories
          ..clear()
          ..addAll(storyBodies);
        _storyIdsByBody
          ..clear()
          ..addEntries(ownStories.where((story) => (story['body']?.toString() ?? '').isNotEmpty).map((story) => MapEntry(
            story['body'].toString(),
            story['id'].toString(),
          )));
        _myStoryIds
          ..clear()
          ..addAll(ownStories.map((story) => story['id'].toString()));
      });
      await prefs.setString('gapino_profile_display_name', _myDisplayName);
      await prefs.setString('gapino_profile_bio', _myBio);
    } catch (_) {
      if (mounted) setState(() {
        _profileDetailsLoaded = true;
        _profileLoadFailed = true;
      });
    } finally {
      _loadingProfileData = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _editLocalProfile() async {
    if (!_profileDetailsLoaded || _savingProfileChanges) return;
    final current = ApiService.instance.currentUser ?? <String, dynamic>{};
    final nameController = TextEditingController(text: _myDisplayName == 'عضو گپینو' ? '' : _myDisplayName);
    final usernameController = TextEditingController(text: current['username']?.toString() ?? '');
    final bioController = TextEditingController(text: _myBio == 'هنوز توضیحی برای پروفایل ثبت نشده است.' ? '' : _myBio);
    var visibility = current['visibility']?.toString() ?? _profileVisibility;
    var discoverable = current['discoverable_by_username'] == true || _discoverableByUsername;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF21191E),
          title: const Text('ویرایش پروفایل آنلاین', style: TextStyle(color: _gold)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: nameController, maxLength: 40, decoration: const InputDecoration(labelText: 'نام نمایشی')),
              const SizedBox(height: 8),
              TextField(controller: usernameController, maxLength: 24, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'نام کاربری', hintText: 'majid_n')),
              const SizedBox(height: 8),
              TextField(controller: bioController, maxLength: 160, maxLines: 3, decoration: const InputDecoration(labelText: 'معرفی کوتاه')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: visibility,
                decoration: const InputDecoration(labelText: 'حریم خصوصی پروفایل'),
                items: const [
                  DropdownMenuItem(value: 'public', child: Text('عمومی')),
                  DropdownMenuItem(value: 'private', child: Text('خصوصی؛ فقط دنبال‌کنندگان پذیرفته‌شده')),
                ],
                onChanged: (value) => setDialogState(() => visibility = value ?? 'public'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('قابل جست‌وجو با نام کاربری'),
                subtitle: const Text('فقط اطلاعات پایهٔ پروفایل در نتایج جست‌وجو نمایش داده می‌شود.'),
                value: discoverable,
                onChanged: (value) => setDialogState(() => discoverable = value),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('انصراف')),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, {
                'name': nameController.text.trim(),
                'username': usernameController.text.trim(),
                'bio': bioController.text.trim(),
                'visibility': visibility,
                'discoverable': discoverable,
              }),
              child: const Text('ذخیره'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
    usernameController.dispose();
    bioController.dispose();
    if (!mounted || result == null) return;
    final nextName = (result['name']?.toString() ?? '').isEmpty ? 'عضو گپینو' : result['name'].toString();
    final nextBio = (result['bio']?.toString() ?? '').isEmpty ? 'هنوز توضیحی برای پروفایل ثبت نشده است.' : result['bio'].toString();
    setState(() => _savingProfileChanges = true);
    try {
      await ApiService.instance.updateProfile(
        displayName: nextName,
        bio: nextBio,
        username: result['username']?.toString() ?? '',
        visibility: result['visibility']?.toString() ?? 'public',
        discoverableByUsername: result['discoverable'] == true,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('gapino_profile_display_name', nextName);
      await prefs.setString('gapino_profile_bio', nextBio);
      await _loadFollowing();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('پروفایل، حریم خصوصی و قابلیت جست‌وجو در سرور ذخیره شد.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.toString().replaceFirst('Exception: ', '')),
      ));
    } finally {
      if (mounted) setState(() => _savingProfileChanges = false);
    }
  }
  Future<void> _lookupRemoteUser() async {
    final username = _lookupPhoneController.text.trim();
    if (_lookingUpRemoteUser) return;
    if (!_consentToManualLookup) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('برای جست‌وجوی دستی، ابتدا توضیح حریم خصوصی را تأیید کنید.'),
      ));
      return;
    }
    if (!ApiService.instance.isLoggedIn || !ApiService.instance.configured) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('برای جست‌وجوی آنلاین، ابتدا وارد حساب شوید و اتصال سرویس را فعال داشته باشید.'),
      ));
      return;
    }
    setState(() {
      _lookingUpRemoteUser = true;
      _foundRemoteUser = null;
    });
    try {
      final user = await ApiService.instance.findUserByUsername(username);
      if (!mounted) return;
      setState(() => _foundRemoteUser = user);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ));
      }
    } finally {
      if (mounted) setState(() => _lookingUpRemoteUser = false);
    }
  }

  Future<void> _openConversationWithFoundUser() async {
    final user = _foundRemoteUser;
    final userId = user?['id']?.toString().trim() ?? '';
    if (userId.isEmpty || _openingConversation) return;
    setState(() => _openingConversation = true);
    try {
      final conversationId = await ApiService.instance.createConversation(userId);
      if (!mounted) return;
      final name = user?['display_name']?.toString().trim();
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => RealConversationPage(
          conversationId: conversationId,
          peerName: name == null || name.isEmpty ? 'گفت‌وگوی خصوصی' : name,
        ),
      ));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ));
      }
    } finally {
      if (mounted) setState(() => _openingConversation = false);
    }
  }

  Future<void> _reportFoundRemoteUser() async {
    final user = _foundRemoteUser;
    final targetUserId = user?['id']?.toString().trim() ?? '';
    if (targetUserId.isEmpty || _submittingUserReport) return;
    final reasonController = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF21191E),
        title: const Text('گزارش تخلف کاربر واقعی', style: TextStyle(color: _gold)),
        content: TextField(
          controller: reasonController,
          autofocus: true,
          minLines: 3,
          maxLines: 5,
          maxLength: 500,
          decoration: const InputDecoration(
            hintText: 'دلیل گزارش را با جزئیات کافی بنویسید (حداقل ۵ نویسه).',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, reasonController.text.trim()),
            child: const Text('ثبت گزارش'),
          ),
        ],
      ),
    );
    reasonController.dispose();
    if (!mounted || reason == null) return;
    if (reason.trim().length < 5 || reason.trim().length > 500) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('توضیح گزارش باید بین ۵ تا ۵۰۰ نویسه باشد.'),
      ));
      return;
    }
    setState(() => _submittingUserReport = true);
    try {
      await ApiService.instance.submitReport(
        targetUserId: targetUserId,
        reason: reason.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('گزارش کاربر واقعی با موفقیت برای بررسی ارسال شد.'),
        ));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ));
      }
    } finally {
      if (mounted) setState(() => _submittingUserReport = false);
    }
  }

  final Set<String> _savingLivePreferences = {};

  Future<void> _saveLivePreference(
    String key,
    Object value,
    Object previous,
    void Function(Object) update,
  ) async {
    if (_savingLivePreferences.contains(key)) return;
    setState(() {
      _savingLivePreferences.add(key);
      update(value);
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = value is bool
          ? await prefs.setBool(key, value)
          : await prefs.setString(key, value.toString());
      if (!saved) throw Exception('live preference was not saved');
    } catch (_) {
      if (mounted) {
        setState(() => update(previous));
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('ذخیرهٔ تنظیم حریم خصوصی انجام نشد؛ مقدار قبلی بازگردانده شد.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _savingLivePreferences.remove(key));
    }
  }

  Future<void> _createLocalStory() async {
    if (_savingStoryChanges) return;
    if (_localStories.length >= 30) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('ظرفیت ۳۰ استوری فعال تکمیل شده است؛ ابتدا یکی را حذف کن.'),
      ));
      return;
    }
    final controller = TextEditingController();
    final story = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF21191E),
        title: const Text('استوری آنلاین تازه', style: TextStyle(color: _gold)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 1000,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'چه چیزی می‌خواهی با دنبال‌کننده‌هایت به اشتراک بگذاری؟'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('انتشار')),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || story == null || story.trim().isEmpty) return;
    setState(() => _savingStoryChanges = true);
    try {
      await ApiService.instance.createStory(story);
      await _loadFollowing();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('استوری در حساب آنلاین منتشر شد.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.toString().replaceFirst('Exception: ', '')),
      ));
    } finally {
      if (mounted) setState(() => _savingStoryChanges = false);
    }
  }

  Future<void> _createImageStory() async {
    if (_savingStoryChanges) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      final extension = picked.name.split('.').last.toLowerCase();
      const mimeTypes = {
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'webp': 'image/webp',
      };
      final contentType = mimeTypes[extension];
      if (contentType == null) throw Exception('فرمت تصویر پشتیبانی نمی‌شود.');
      final bytes = await picked.readAsBytes();
      if (bytes.length > 15 * 1024 * 1024) throw Exception('حجم تصویر باید کمتر از ۱۵ مگابایت باشد.');
      setState(() => _savingStoryChanges = true);
      final path = await ApiService.instance.uploadStoryImage(bytes, extension: extension, contentType: contentType);
      await ApiService.instance.createStory('', mediaPath: path);
      await _loadFollowing();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('استوری تصویری در حساب آنلاین منتشر شد.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _savingStoryChanges = false);
    }
  }

  Future<void> _deleteOnlineStory(String storyId) async {
    if (_savingStoryChanges) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف استوری؟'),
        content: const Text('استوری و فایل تصویری خصوصی آن حذف می‌شود.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _savingStoryChanges = true);
    try {
      await ApiService.instance.deleteStory(storyId);
      await _loadFollowing();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _savingStoryChanges = false);
    }
  }
  Future<void> _editOrDeleteLocalStory(String story) async {
    final storyId = _storyIdsByBody[story];
    if (storyId == null) return;
    final controller = TextEditingController(text: story);
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF21191E),
        title: const Text('مدیریت استوری آنلاین', style: TextStyle(color: _gold)),
        content: TextField(
          controller: controller,
          maxLength: 1000,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'متن استوری'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, 'cancel'), child: const Text('انصراف')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, 'delete'),
            child: const Text('حذف', style: TextStyle(color: Colors.redAccent))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, 'save'), child: const Text('ذخیرهٔ تغییرات')),
        ],
      ),
    );
    final edited = controller.text.trim();
    controller.dispose();
    if (!mounted || action == null || action == 'cancel') return;
    if (action == 'save' && edited.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('متن استوری نمی‌تواند خالی باشد.')));
      return;
    }
    if (_savingStoryChanges) return;
    setState(() => _savingStoryChanges = true);
    try {
      if (action == 'delete') {
        await ApiService.instance.deleteStory(storyId);
      } else {
        await ApiService.instance.updateStory(storyId, edited);
      }
      await _loadFollowing();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(action == 'delete' ? 'استوری آنلاین حذف شد.' : 'استوری آنلاین ویرایش شد.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.toString().replaceFirst('Exception: ', '')),
      ));
    } finally {
      if (mounted) setState(() => _savingStoryChanges = false);
    }
  }

  Future<void> _clearLocalStories() async {
    if (_myStoryIds.isEmpty || _savingStoryChanges) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF21191E),
        title: const Text('حذف همهٔ استوری‌های من؟', style: TextStyle(color: _gold)),
        content: const Text('این استوری‌ها از حساب آنلاین تو حذف می‌شوند.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('حذف همه')),
        ],
      ),
    );
    if (confirmed != true || !mounted || _savingStoryChanges) return;
    setState(() => _savingStoryChanges = true);
    try {
      for (final id in _myStoryIds.toSet()) {
        await ApiService.instance.deleteStory(id);
      }
      await _loadFollowing();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('استوری‌های حساب آنلاین حذف شدند.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.toString().replaceFirst('Exception: ', '')),
      ));
    } finally {
      if (mounted) setState(() => _savingStoryChanges = false);
    }
  }

  Future<void> _toggleFollow(String userId) async {
    if (_savingFollowChanges || userId.isEmpty) return;
    final status = _followStatuses[userId];
    final shouldUnfollow = status == 'accepted' || status == 'pending';
    setState(() => _savingFollowChanges = true);
    try {
      if (shouldUnfollow) {
        await ApiService.instance.unfollowUser(userId);
      } else {
        await ApiService.instance.followUser(userId);
      }
      final ids = await ApiService.instance.fetchFollowingIds();
      final profiles = await ApiService.instance.fetchFollowingProfiles();
      final statuses = await ApiService.instance.fetchFollowStatuses();
      if (mounted) setState(() {
        _following
          ..clear()
          ..addAll(ids);
        _followingProfiles = profiles;
        _followStatuses = statuses;
      });
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.toString().replaceFirst('Exception: ', '')),
      ));
    } finally {
      if (mounted) setState(() => _savingFollowChanges = false);
    }
  }

  Future<void> _respondFollowRequest(String followerId, bool accept) async {
    if (_savingFollowChanges) return;
    setState(() => _savingFollowChanges = true);
    try {
      await ApiService.instance.respondToFollowRequest(
        followerId,
        accept: accept,
      );
      final requests = await ApiService.instance.fetchIncomingFollowRequests();
      if (mounted) setState(() => _incomingFollowRequests = requests);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(accept ? 'درخواست دنبال‌کردن پذیرفته شد.' : 'درخواست رد شد.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.toString().replaceFirst('Exception: ', '')),
      ));
    } finally {
      if (mounted) setState(() => _savingFollowChanges = false);
    }
  }

  Future<void> _blockFoundRemoteUser() async {
    final userId = _foundRemoteUser?['id']?.toString() ?? '';
    if (userId.isEmpty || _blockingUser) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('مسدودکردن این حساب؟'),
        content: const Text('پس از مسدودسازی، ارتباط خصوصی و نمایش محتوای اجتماعی بین دو حساب محدود می‌شود.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('مسدودکردن')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _blockingUser = true);
    try {
      await ApiService.instance.blockUser(userId);
      setState(() => _foundRemoteUser = null);
      await _loadFollowing();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('حساب مسدود شد و رابطهٔ دنبال‌کردن دوطرفه حذف شد.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.toString().replaceFirst('Exception: ', '')),
      ));
    } finally {
      if (mounted) setState(() => _blockingUser = false);
    }
  }

  Future<void> _clearFollowing() async {
    if (_following.isEmpty || _savingFollowChanges) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF21191E),
        title: const Text('لغو همهٔ دنبال‌کردن‌ها؟', style: TextStyle(color: _gold)),
        content: const Text('ارتباط‌های دنبال‌کردن حساب آنلاین تو حذف می‌شوند.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('لغو همه')),
        ],
      ),
    );
    if (confirmed != true || !mounted || _savingFollowChanges) return;
    final previous = Set<String>.from(_following);
    setState(() => _savingFollowChanges = true);
    try {
      for (final id in previous) {
        await ApiService.instance.unfollowUser(id);
      }
      await _loadFollowing();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('دنبال‌کردن‌های حساب آنلاین لغو شدند.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.toString().replaceFirst('Exception: ', '')),
      ));
    } finally {
      if (mounted) setState(() => _savingFollowChanges = false);
    }
  }

  static const _people = [
    _SocialPerson('آوای باران', '@ava.rain', 'علاقه‌مند به کتاب، هنر و گفت‌وگوهای تازه', '۲٫۴ هزار', '۱۸۶', Icons.auto_awesome, Color(0xFFB76E79)),
    _SocialPerson('آرمان‌نگر', '@arman.view', 'ایده‌ها را به تجربه‌های تازه تبدیل می‌کنم.', '۱٫۸ هزار', '۲۴۱', Icons.visibility, Color(0xFF547C9A)),
    _SocialPerson('ماه‌چهر', '@mah.chehr', 'دنیای کوچک من؛ رنگ‌ها، موسیقی و یادگیری', '۹۶۰', '۳۱۲', Icons.palette, Color(0xFF9575CD)),
  ];
  static const _channels = [
    _SocialPerson('باشگاه دانایی', '@danayi.club', 'دانستنی‌ها، پرسش‌های روز و نکته‌های کوتاه', '۱۲٫۶ هزار', '۲۱', Icons.psychology, Color(0xFFB58B3B)),
    _SocialPerson('پنجره فناوری', '@tech.window', 'خبرها و ایده‌های ساده از دنیای فناوری', '۸٫۲ هزار', '۳۴', Icons.devices, Color(0xFF3D8C91)),
  ];

  @override
  void dispose() {
    final channel = _socialChannel;
    if (channel != null) {
      unawaited(() async {
        await Supabase.instance.client.removeChannel(channel);
      }());
    }
    _tabs.dispose();
    _searchController.dispose();
    _lookupPhoneController.dispose();
    super.dispose();
  }

  Widget _profileMetric(IconData icon, String value, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: _gold, size: 15),
      const SizedBox(width: 5),
      Text(value, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10)),
    ],
  );

  Widget _story(String label, Color color, {bool add = false, bool disabled = false}) {
    final matches = _remoteStories
        .where((item) => item['author_name']?.toString() == label)
        .toList(growable: false);
    final story = matches.isEmpty ? null : matches.first;
    final ownId = ApiService.instance.currentUser?['id']?.toString() ?? '';
    final isOwnStory = story != null &&
        story['author_id']?.toString() == ownId;
    return SizedBox(
      width: 76,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _savingStoryChanges || disabled
            ? null
            : () {
                if (add) {
                  _createLocalStory();
                  return;
                }
                if (story == null) return;
                showDialog<void>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    backgroundColor: const Color(0xFF21191E),
                    title: Text(label, style: const TextStyle(color: _gold)),
                    content: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if ((story['body']?.toString() ?? '').isNotEmpty)
                            Text(
                              story['body'].toString(),
                              style: const TextStyle(color: Colors.white, height: 1.7),
                            ),
                          if ((story['media_path']?.toString() ?? '').isNotEmpty) ...[
                            const SizedBox(height: 10),
                            FutureBuilder<String>(
                              future: ApiService.instance.signedStoryMediaUrl(story['media_path'].toString()),
                              builder: (context, snapshot) {
                                if (!snapshot.hasData) {
                                  return const SizedBox(height: 180, child: Center(child: CircularProgressIndicator()));
                                }
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.network(
                                    snapshot.data!,
                                    width: 260,
                                    height: 220,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => const Text('تصویر در دسترس نیست.'),
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: const Text('بستن'),
                      ),
                    ],
                  ),
                );
              },
        onLongPress: isOwnStory
            ? () {
                final body = story['body']?.toString() ?? '';
                if (body.isEmpty) {
                  _deleteOnlineStory(story['id'].toString());
                } else {
                  _editOrDeleteLocalStory(body);
                }
              }
            : null,
        child: Column(children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2.2),
            ),
            child: CircleAvatar(
              radius: 25,
              backgroundColor: color.withValues(alpha: .22),
              child: Icon(
                add ? Icons.add : Icons.auto_awesome,
                color: add ? _gold : Colors.white,
                size: 25,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, color: Colors.white70),
          ),
        ]),
      ),
    );
  }

  Widget _personCard(_SocialPerson person, {required bool channel}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _surface.withValues(alpha: .94),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _gold.withValues(alpha: .28)),
        boxShadow: [BoxShadow(color: _red.withValues(alpha: .12), blurRadius: 16)],
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(
          radius: 27,
          backgroundColor: person.color.withValues(alpha: .25),
          child: Icon(person.icon, color: person.color, size: 28),
        ),
        const SizedBox(width: 11),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(person.name,
            style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white, fontSize: 14)),
          Text(person.handle, textDirection: TextDirection.ltr,
            style: const TextStyle(color: _gold, fontSize: 10)),
          const SizedBox(height: 5),
          Text(person.bio,
            style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.5)),
          const SizedBox(height: 8),
          const Text(
            'نمونهٔ نمایشی؛ این کارت حساب واقعی نیست و امکان دنبال‌کردن یا پیام‌دادن ندارد.',
            style: TextStyle(color: Colors.white54, fontSize: 10, height: 1.5),
          ),
        ])),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: Colors.transparent,
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 18, 14, 24), children: [
        Row(children: [
          Container(width: 50, height: 50,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [_red, Color(0xFF650018)]),
              border: Border.all(color: _gold, width: 1.5),
              boxShadow: [BoxShadow(color: _red.withValues(alpha: .28), blurRadius: 13, offset: const Offset(0, 4))],
            ),
            child: Stack(alignment: Alignment.center, children: const [
              Positioned(left: 7, top: 10, child: Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 25)),
              Positioned(right: 6, bottom: 8, child: Icon(Icons.chat_bubble_rounded, color: _gold, size: 22)),
              Positioned(right: 10, top: 8, child: Icon(Icons.favorite, color: _red, size: 10)),
            ])),
          const SizedBox(width: 11),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('YOU & ME', textDirection: TextDirection.ltr,
              style: TextStyle(color: _gold, fontSize: 23, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
            Text('استوری و دنبال‌کردن آنلاین', style: TextStyle(color: Colors.white60, fontSize: 11)),
          ])),
          const Icon(Icons.notifications_none_rounded, color: _gold, size: 25),
        ]),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: _surface.withValues(alpha: .92),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: _gold.withValues(alpha: .32)),
          ),
          child: Row(children: [
            CircleAvatar(
              radius: 23,
              backgroundColor: _gold.withValues(alpha: .16),
              child: const Icon(Icons.person_outline, color: _gold, size: 25),
            ),
            const SizedBox(width: 11),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_profileDetailsLoaded ? _myDisplayName : 'در حال بارگذاری هویت…',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 3),
              Text(_myBio, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white60, fontSize: 10, height: 1.5)),
              const SizedBox(height: 3),
              Text(
                _profileLoadedFromServer
                    ? 'پروفایل، استوری و دنبال‌کردن از حساب آنلاین'
                    : 'همگام‌سازی آنلاین پروفایل تأیید نشده',
                style: const TextStyle(color: Colors.white38, fontSize: 9),
              ),
            ])),
            IconButton(
              tooltip: 'ویرایش پروفایل آنلاین',
              onPressed: _profileDetailsLoaded && !_savingProfileChanges
                  ? _editLocalProfile
                  : null,
              icon: _savingProfileChanges
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(strokeWidth: 2, color: _gold),
                    )
                  : const Icon(Icons.edit_outlined, color: _gold, size: 19),
            ),
            IconButton(
              tooltip: 'به‌روزرسانی اطلاعات پروفایل',
              onPressed: _loadingProfileData ? null : _loadFollowing,
              icon: _loadingProfileData
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: _gold))
                  : const Icon(Icons.refresh_rounded, color: _gold, size: 20),
            ),
          ]),
        ),
        Container(
          margin: const EdgeInsets.only(top: 9),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            color: _surface.withValues(alpha: .72),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: _gold.withValues(alpha: .16)),
          ),
          child: Wrap(spacing: 18, runSpacing: 7, children: [
            _profileMetric(Icons.people_alt_outlined, '${_following.length}', 'دنبال‌شدهٔ آنلاین'),
            _profileMetric(Icons.auto_awesome_outlined, '${_localStories.length}/۳۰', 'استوری آنلاین'),
          ]),
        ),
        if (_profileLoadFailed)
          Container(
            margin: const EdgeInsets.only(top: 9),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orangeAccent.withValues(alpha: .35)),
            ),
            child: Row(children: [
              const Expanded(child: Text(
                'بارگذاری اطلاعات محلی کامل نشد؛ ممکن است نام و معرفی نمایش‌داده‌شده پیش‌فرض باشند.',
                style: TextStyle(color: Colors.orangeAccent, fontSize: 10, height: 1.5),
              )),
              TextButton(
                onPressed: _loadingProfileData ? null : _loadFollowing,
                child: Text(_loadingProfileData ? 'در حال تلاش…' : 'تلاش دوباره', style: const TextStyle(fontSize: 10)),
              ),
            ]),
          ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: _surface.withValues(alpha: .94),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _gold.withValues(alpha: .3)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('جست‌وجوی عضو واقعی و گزارش تخلف',
              style: TextStyle(color: _gold, fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 5),
            const Text(
              'برای جست‌وجوی عضو واقعی، نام کاربری را وارد کن. کارت‌های نمایشی پایین صفحه حساب واقعی نیستند و قابل گزارش یا دنبال‌کردن نیستند.',
              style: TextStyle(color: Colors.white60, fontSize: 10, height: 1.6),
            ),
            const SizedBox(height: 9),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _consentToManualLookup,
              onChanged: _lookingUpRemoteUser
                  ? null
                  : (value) => setState(() {
                      _consentToManualLookup = value ?? false;
                      _foundRemoteUser = null;
                    }),
              title: const Text(
                'می‌دانم فقط نام کاربری‌ای که وارد می‌کنم برای جست‌وجو به سرور فرستاده می‌شود.',
                style: TextStyle(color: Colors.white70, fontSize: 11),
              ),
              subtitle: const Text(
                'دفترچه تلفن من خوانده یا بارگذاری نمی‌شود؛ فقط حساب‌هایی نمایش داده می‌شوند که جست‌وجو با نام کاربری را فعال کرده‌اند.',
                style: TextStyle(color: Colors.white54, fontSize: 10, height: 1.5),
              ),
              activeColor: _gold,
              controlAffinity: ListTileControlAffinity.leading,
            ),
            Row(children: [
              Expanded(child: TextField(
                controller: _lookupPhoneController,
                keyboardType: TextInputType.text,
                textDirection: TextDirection.ltr,
                maxLength: 24,
                buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
                decoration: const InputDecoration(
                  hintText: '@نام_کاربری',
                  prefixIcon: Icon(Icons.person_search_outlined, color: _gold),
                  counterText: '',
                ),
                onSubmitted: (_) => _lookupRemoteUser(),
              )),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'جست‌وجوی نام کاربری آنلاین',
                onPressed: (_lookingUpRemoteUser || !_consentToManualLookup) ? null : _lookupRemoteUser,
                icon: _lookingUpRemoteUser
                    ? const SizedBox(width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.search),
              ),
            ]),
            if (_foundRemoteUser != null) ...[
              const Divider(color: Colors.white24),
              Row(children: [
                const CircleAvatar(
                  radius: 20,
                  backgroundColor: Color(0x332DAD55),
                  child: Icon(Icons.verified_user_outlined, color: _gold),
                ),
                const SizedBox(width: 9),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    (_foundRemoteUser!['display_name']?.toString().trim().isNotEmpty ?? false)
                        ? _foundRemoteUser!['display_name'].toString()
                        : 'کاربر گپینو',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  const Text('پروفایل واقعی از سرور دریافت شده است',
                    style: TextStyle(color: Colors.white54, fontSize: 10)),
                ])),
                Wrap(spacing: 6, children: [
                  OutlinedButton.icon(
                    onPressed: _savingFollowChanges
                        ? null
                        : () => _toggleFollow(_foundRemoteUser!['id'].toString()),
                    icon: const Icon(Icons.person_add_alt_1, size: 16),
                    label: Text(_followStatuses[_foundRemoteUser!['id'].toString()] == 'pending'
                        ? 'درخواست ارسال شد'
                        : (_followStatuses[_foundRemoteUser!['id'].toString()] == 'accepted'
                            ? 'لغو دنبال‌کردن' : 'دنبال‌کردن')),
                  ),
                  OutlinedButton.icon(
                    onPressed: _openingConversation ? null : _openConversationWithFoundUser,
                    icon: _openingConversation
                        ? const SizedBox(width: 14, height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.chat_bubble_outline, size: 16),
                    label: const Text('گفت‌وگو'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _blockingUser ? null : _blockFoundRemoteUser,
                    icon: _blockingUser
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.block_outlined, size: 16),
                    label: const Text('مسدودسازی'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _submittingUserReport ? null : _reportFoundRemoteUser,
                    icon: _submittingUserReport
                        ? const SizedBox(width: 14, height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.flag_outlined, size: 16),
                    label: Text(_submittingUserReport ? 'در حال ارسال' : 'گزارش'),
                  ),
                ]),
              ]),
            ],
          ]),
        ),
        const SizedBox(height: 18),
        Row(children: [
          const Text('استوری‌های آنلاین',
            style: TextStyle(color: _gold, fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(width: 7),
          Text(
            '${_remoteStories.length} فعال',
            style: const TextStyle(color: Colors.white38, fontSize: 10),
          ),
          const Spacer(),
          if (_localStories.isNotEmpty)
            TextButton(
              onPressed: _savingStoryChanges ? null : _clearLocalStories,
              child: Text(
                _savingStoryChanges ? 'در حال ذخیره…' : 'حذف استوری‌های من',
                style: const TextStyle(color: Colors.white60, fontSize: 10),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          height: 86,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _story('استوری من', _gold, add: true),
              SizedBox(
                width: 76,
                child: InkWell(
                  onTap: _savingStoryChanges ? null : _createImageStory,
                  borderRadius: BorderRadius.circular(14),
                  child: const Column(children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: Color(0x332DAD55),
                      child: Icon(Icons.add_photo_alternate_outlined, color: _gold),
                    ),
                    SizedBox(height: 5),
                    Text('تصویر', style: TextStyle(fontSize: 10, color: Colors.white70)),
                  ]),
                ),
              ),
              ..._remoteStories.take(20).map((story) => _story(
                story['author_name']?.toString() ?? 'عضو گپینو',
                const Color(0xFFE45C83),
              )),
            ],
          ),
        ),
        if (_remoteStories.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'هنوز استوری فعالی در دسترس نیست. اولین استوری را منتشر کن.',
              style: TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ),
        const SizedBox(height: 12),
        if (_incomingFollowRequests.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _surface.withValues(alpha: .94),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _gold.withValues(alpha: .28)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('درخواست‌های دنبال‌کردن • ${_incomingFollowRequests.length}',
                style: const TextStyle(color: _gold, fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 8),
              ..._incomingFollowRequests.map((request) {
                final followerId = request['follower_id']?.toString() ?? '';
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(request['display_name']?.toString() ?? 'عضو گپینو',
                    style: const TextStyle(color: Colors.white, fontSize: 12)),
                  subtitle: Text('@' + (request['username']?.toString() ?? ''),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(color: Colors.white38, fontSize: 10)),
                  trailing: Wrap(spacing: 4, children: [
                    IconButton(
                      tooltip: 'پذیرفتن درخواست',
                      onPressed: _savingFollowChanges ? null : () => _respondFollowRequest(followerId, true),
                      icon: const Icon(Icons.check_circle_outline, color: Colors.greenAccent),
                    ),
                    IconButton(
                      tooltip: 'رد درخواست',
                      onPressed: _savingFollowChanges ? null : () => _respondFollowRequest(followerId, false),
                      icon: const Icon(Icons.close, color: Colors.redAccent),
                    ),
                  ]),
                );
              }),
            ]),
          ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _surface.withValues(alpha: .94),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _gold.withValues(alpha: .28)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(child: Text('دنبال‌شده‌های حساب آنلاین',
                style: TextStyle(color: _gold, fontWeight: FontWeight.bold, fontSize: 14))),
              Text('${_followingProfiles.length} عضو',
                style: const TextStyle(color: Colors.white54, fontSize: 10)),
              if (_followingProfiles.isNotEmpty) ...[
                const SizedBox(width: 4),
                TextButton(
                  onPressed: _savingFollowChanges ? null : _clearFollowing,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('لغو همه', style: TextStyle(fontSize: 10)),
                ),
              ],
            ]),
            const SizedBox(height: 7),
            if (_followingProfiles.isEmpty)
              const Text(
                'هنوز حساب واقعی‌ای را دنبال نکرده‌ای. با جست‌وجوی نام کاربری، اعضای گپینو را پیدا کن.',
                style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.6),
              )
            else
              ..._followingProfiles.map((profile) {
                final id = profile['id']?.toString() ?? '';
                final handle = profile['username']?.toString() ?? '';
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    radius: 17,
                    backgroundColor: Color(0x332DAD55),
                    child: Icon(Icons.person_outline, size: 17, color: _gold),
                  ),
                  title: Text(
                    profile['display_name']?.toString() ?? 'عضو گپینو',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                  subtitle: Text(
                    '@' + handle,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(color: Colors.white38, fontSize: 10),
                  ),
                  trailing: TextButton(
                    onPressed: _savingFollowChanges ? null : () => _toggleFollow(id),
                    child: const Text('لغو دنبال‌کردن',
                      style: TextStyle(color: Colors.white60, fontSize: 10)),
                  ),
                );
              }),
            const Text(
              'این فهرست از رابطه‌های دنبال‌کردن سرور دریافت می‌شود.',
              style: TextStyle(color: Colors.white38, fontSize: 9),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _surface.withValues(alpha: .94),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _gold.withValues(alpha: .28)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Icon(Icons.wifi_tethering_rounded, color: _gold, size: 20),
              SizedBox(width: 8),
              Text('پخش زندهٔ تصویری', style: TextStyle(
                color: _gold, fontWeight: FontWeight.bold, fontSize: 14,
              )),
            ]),
            const SizedBox(height: 5),
            const Text(
              'ارسال فایل ویدئویی در گپینو غیرفعال است؛ پخش زندهٔ بدون ذخیرهٔ فایل، پس از راه‌اندازی سرویس امن و ابزارهای نظارت قابل فعال‌سازی خواهد بود.',
              style: TextStyle(color: Colors.white60, fontSize: 10, height: 1.6),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _liveAudience,
              dropdownColor: const Color(0xFF21191E),
              decoration: const InputDecoration(
                labelText: 'مخاطبان پیش‌فرض پخش',
                labelStyle: TextStyle(color: Colors.white70, fontSize: 11),
                enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: Colors.white24),
                ),
              ),
              items: const [
                DropdownMenuItem(value: 'همه', child: Text('همه')),
                DropdownMenuItem(value: 'دنبال‌کنندگان', child: Text('دنبال‌کنندگان')),
                DropdownMenuItem(value: 'فقط من', child: Text('فقط من')),
              ],
              onChanged: (value) {
                if (value == null || _savingLivePreferences.contains('gapino_live_audience')) return;
                _saveLivePreference(
                  'gapino_live_audience', value, _liveAudience,
                  (next) => _liveAudience = next.toString(),
                );
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              activeColor: _gold,
              value: _liveCommentsEnabled,
              title: const Text('اجازهٔ دیدگاه هنگام پخش', style: TextStyle(
                color: Colors.white70, fontSize: 11,
              )),
              subtitle: const Text('پیش‌فرض خاموش؛ تا راه‌اندازی ابزار نظارت فعال نمی‌شود.',
                style: TextStyle(color: Colors.white38, fontSize: 9)),
              onChanged: _savingLivePreferences.contains('gapino_live_comments')
                  ? null
                  : (value) => _saveLivePreference(
                      'gapino_live_comments', value, _liveCommentsEnabled,
                      (next) => _liveCommentsEnabled = next as bool,
                    ),
            ),
            const Text(
              'این انتخاب‌ها فعلاً فقط روی دستگاه ذخیره می‌شوند و تا اتصال سرویس پخش، محدودیت واقعی دسترسی ایجاد نمی‌کنند.',
              style: TextStyle(color: Colors.white38, fontSize: 9, height: 1.5),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              OutlinedButton.icon(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('شروع پخش زنده'),
                    content: const Text(
                      'این قابلیت هنوز فعال نیست. پیش از راه‌اندازی، سرویس پخش، مجوز دوربین و میکروفون، تنظیم مخاطبان، گزارش تخلف و امکان توقف فوری پخش باید آماده شوند.',
                    ),
                    actions: [TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('متوجه شدم'),
                    )],
                  ),
                ),
                icon: const Icon(Icons.play_circle_outline, size: 17),
                label: const Text('شروع پخش'),
              ),
              OutlinedButton.icon(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('تماشای پخش زنده'),
                    content: const Text(
                      'فهرست پخش‌های زنده پس از راه‌اندازی سرویس و ابزارهای گزارش و مدیریت محتوا نمایش داده می‌شود.',
                    ),
                    actions: [TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('بستن'),
                    )],
                  ),
                ),
                icon: const Icon(Icons.live_tv_outlined, size: 17),
                label: const Text('تماشای زنده'),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(15),
            border: Border.all(color: _gold.withValues(alpha: .3))),
          child: TabBar(
            controller: _tabs,
            indicatorColor: _gold,
            labelColor: _gold,
            unselectedLabelColor: Colors.white60,
            tabs: [
              Tab(text: 'پیج کاربران (${_people.length})'),
              Tab(text: 'کانال‌ها (${_channels.length})'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _searchController,
          onChanged: (value) => setState(() => _searchQuery = value.trim().toLowerCase()),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'جست‌وجوی نام، شناسه یا معرفی…',
            prefixIcon: const Icon(Icons.search, color: _gold),
            suffixIcon: _searchQuery.isEmpty
                ? null
                : IconButton(
                    tooltip: 'پاک‌کردن جست‌وجو',
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                    icon: const Icon(Icons.close, color: Colors.white60),
                  ),
            filled: true,
            fillColor: _surface.withValues(alpha: .92),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide(color: _gold.withValues(alpha: .28)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide(color: _gold.withValues(alpha: .28)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        AnimatedBuilder(animation: _tabs, builder: (context, _) {
          final items = _tabs.index == 0 ? _people : _channels;
          final filtered = items.where((person) {
            if (_searchQuery.isEmpty) return true;
            final searchable = '${person.name} ${person.handle} ${person.bio}'.toLowerCase();
            return searchable.contains(_searchQuery);
          }).toList();
          if (filtered.isEmpty) {
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              decoration: BoxDecoration(
                color: _surface.withValues(alpha: .8),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: _gold.withValues(alpha: .2)),
              ),
              child: const Text(
                'در پیش‌نمایش نمونه‌ای با این عبارت پیدا نشد. برای اعضای واقعی از جست‌وجوی نام کاربری استفاده کن.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60, fontSize: 12),
              ),
            );
          }
          return Column(
            children: filtered
                .map((person) => _personCard(person, channel: _tabs.index == 1))
                .toList(),
          );
        }),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: _red.withValues(alpha: .12), borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _red.withValues(alpha: .35))),
          child: const Text('جست‌وجوی نام کاربری، دنبال‌کردن، استوری متنی، پیام خصوصی و گزارش تخلف به زیرساخت آنلاین متصل شده‌اند. کارت‌های نمونه فقط پیش‌نمایش‌اند. تطبیق خودکار دفترچه تلفن و انتشار رسانه‌ای هنوز فعال نشده است.',
            style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.7)),
        ),
        const SizedBox(height: 12),
        const Center(child: Column(children: [
          Text('Majid Naraghizadeh  •  Founder & Creator',
            textDirection: TextDirection.ltr,
            style: TextStyle(color: _gold, fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: .2)),
          SizedBox(height: 4),
          Text('گپینو؛ یک هویت تازه',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w600)),
        ])),
        const SizedBox(height: 18),
      ]),
    ),
  );
}

class _SocialPerson {
  final String name, handle, bio, followers, following;
  final IconData icon;
  final Color color;
  const _SocialPerson(this.name, this.handle, this.bio, this.followers, this.following, this.icon, this.color);
}
