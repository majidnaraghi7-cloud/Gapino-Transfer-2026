import 'package:flutter/material.dart';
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
  bool _showFollowingOnly = false;
  final Set<String> _following = {};
  final List<String> _localStories = [];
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

  Future<void> _loadFollowing() async {
    if (_loadingProfileData) return;
    _loadingProfileData = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedStories = prefs.getStringList('gapino_local_stories') ?? const <String>[];
      final uniqueStories = savedStories.toSet().toList();
      if (uniqueStories.length != savedStories.length) {
        await prefs.setStringList('gapino_local_stories', uniqueStories);
      }
      if (!mounted) return;
      setState(() {
        _following
          ..clear()
          ..addAll(prefs.getStringList('gapino_you_me_following') ?? const []);
        _localStories
          ..clear()
          ..addAll(uniqueStories);
        final savedName = prefs.getString('gapino_profile_display_name') ?? '';
        final savedBio = prefs.getString('gapino_profile_bio') ?? '';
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
      if (api.isLoggedIn && api.configured) {
        try {
          final remote = await api.me();
          final remoteName = remote['display_name']?.toString().trim() ?? '';
          final remoteBio = remote['bio']?.toString().trim() ?? '';
          if (!mounted) return;
          setState(() {
            _myDisplayName = remoteName.isEmpty ? 'عضو گپینو' : remoteName;
            _myBio = remoteBio.isEmpty ? 'هنوز توضیحی برای پروفایل ثبت نشده است.' : remoteBio;
            _profileLoadedFromServer = true;
          });
          await prefs.setString('gapino_profile_display_name', _myDisplayName);
          await prefs.setString('gapino_profile_bio', _myBio);
        } catch (_) {
          // Preserve the last local snapshot when the account server is unavailable.
        }
      }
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
    final nameController = TextEditingController(text: _myDisplayName == 'عضو گپینو' ? '' : _myDisplayName);
    final bioController = TextEditingController(text: _myBio == 'هنوز توضیحی برای پروفایل ثبت نشده است.' ? '' : _myBio);
    final result = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF21191E),
        title: const Text('ویرایش پروفایل آنلاین', style: TextStyle(color: _gold)),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameController, maxLength: 40, decoration: const InputDecoration(labelText: 'نام نمایشی')),
          const SizedBox(height: 8),
          TextField(controller: bioController, maxLength: 160, maxLines: 3, decoration: const InputDecoration(labelText: 'معرفی کوتاه')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, [nameController.text.trim(), bioController.text.trim()]), child: const Text('ذخیره')),
        ],
      ),
    );
    nameController.dispose();
    bioController.dispose();
    if (!mounted || result == null) return;
    final nextName = result[0].isEmpty ? 'عضو گپینو' : result[0];
    final nextBio = result[1].isEmpty ? 'هنوز توضیحی برای پروفایل ثبت نشده است.' : result[1];
    final previousName = _myDisplayName;
    final previousBio = _myBio;
    setState(() => _savingProfileChanges = true);
    String? oldName;
    String? oldBio;
    var profileSnapshotCaptured = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      oldName = prefs.getString('gapino_profile_display_name');
      oldBio = prefs.getString('gapino_profile_bio');
      profileSnapshotCaptured = true;
      final nameSaved = await prefs.setString('gapino_profile_display_name', nextName);
      if (!nameSaved) throw Exception('profile name was not saved');
      final bioSaved = await prefs.setString('gapino_profile_bio', nextBio);
      if (!bioSaved) {
        final nameRestored = oldName == null
            ? await prefs.remove('gapino_profile_display_name')
            : await prefs.setString('gapino_profile_display_name', oldName);
        if (!nameRestored) throw Exception('profile name rollback failed');
        throw Exception('profile bio was not saved');
      }
      await ApiService.instance.updateProfile(displayName: nextName, bio: nextBio);
      if (mounted) setState(() {
        _myDisplayName = nextName;
        _myBio = nextBio;
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('پروفایل در حساب آنلاین ذخیره شد.'),
      ));
    } catch (_) {
      var rollbackSucceeded = false;
      try {
        if (profileSnapshotCaptured) {
          final prefs = await SharedPreferences.getInstance();
          final nameRestored = oldName == null
              ? await prefs.remove('gapino_profile_display_name')
              : await prefs.setString('gapino_profile_display_name', oldName);
          final bioRestored = oldBio == null
              ? await prefs.remove('gapino_profile_bio')
              : await prefs.setString('gapino_profile_bio', oldBio);
          rollbackSucceeded = nameRestored && bioRestored;
        }
      } catch (_) {
        rollbackSucceeded = false;
      }
      if (mounted) setState(() {
        _myDisplayName = previousName;
        _myBio = previousBio;
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(rollbackSucceeded
            ? 'ذخیرهٔ پروفایل انجام نشد؛ اطلاعات قبلی حفظ شدند.'
            : 'ذخیره و بازیابی کامل پروفایل تأیید نشد؛ اطلاعات محلی را بررسی کن.'),
      ));
    } finally {
      if (mounted) setState(() => _savingProfileChanges = false);
    }
  }

  Future<void> _lookupRemoteUser() async {
    final phone = _lookupPhoneController.text.trim();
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
      final user = await ApiService.instance.findUserByPhone(phone);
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
        content: Text('ظرفیت ۳۰ استوری محلی تکمیل شده است؛ ابتدا یکی از استوری‌های قبلی را حذف کن.'),
      ));
      return;
    }
    final controller = TextEditingController();
    final story = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF21191E),
        title: const Text('استوری متنی تازه', style: TextStyle(color: _gold)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 240,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'چه چیزی می‌خواهی با خودت ثبت کنی؟'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('ذخیرهٔ محلی')),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || story == null || story.trim().isEmpty) return;
    final normalizedStory = story.trim();
    if (_localStories.contains(normalizedStory)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('این متن قبلاً در استوری‌های محلی ثبت شده است.'),
      ));
      return;
    }
    if (_savingStoryChanges) return;
    if (_localStories.length >= 30) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('ظرفیت ۳۰ استوری محلی تکمیل شده است؛ ابتدا یکی از استوری‌های قبلی را حذف کن.'),
      ));
      return;
    }
    final next = <String>[normalizedStory, ..._localStories];
    setState(() => _savingStoryChanges = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setStringList('gapino_local_stories', next);
      if (!saved) throw Exception('local story was not saved');
      if (mounted) setState(() { _localStories..clear()..addAll(next); });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('استوری متنی فقط روی همین دستگاه ذخیره شد؛ هنوز منتشر نشده است.'),
      ));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('ذخیرهٔ استوری انجام نشد؛ دوباره تلاش کن.'),
      ));
    } finally {
      if (mounted) setState(() => _savingStoryChanges = false);
    }
  }

  Future<void> _editOrDeleteLocalStory(String story) async {
    final controller = TextEditingController(text: story);
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF21191E),
        title: const Text('مدیریت استوری محلی', style: TextStyle(color: _gold)),
        content: TextField(
          controller: controller,
          maxLength: 240,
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
    final next = List<String>.from(_localStories);
    final index = next.indexOf(story);
    if (index < 0) return;
    if (action == 'delete') {
      next.removeAt(index);
    } else {
      if (edited.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('متن استوری نمی‌تواند خالی باشد.')));
        return;
      }
      if (edited != story && next.contains(edited)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('این متن در استوری‌های محلی دیگر وجود دارد.'),
        ));
        return;
      }
      next[index] = edited;
    }
    if (_savingStoryChanges) return;
    setState(() => _savingStoryChanges = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setStringList('gapino_local_stories', next);
      if (!saved) throw Exception('local story update failed');
      if (mounted) setState(() { _localStories..clear()..addAll(next); });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(action == 'delete' ? 'استوری محلی حذف شد.' : 'استوری محلی ویرایش شد.'),
      ));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('ذخیرهٔ تغییرات استوری انجام نشد؛ نسخهٔ قبلی حفظ شد.'),
      ));
    } finally {
      if (mounted) setState(() => _savingStoryChanges = false);
    }
  }

  Future<void> _clearLocalStories() async {
    if (_localStories.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF21191E),
        title: const Text('حذف همهٔ استوری‌های محلی؟', style: TextStyle(color: _gold)),
        content: const Text('این کار فقط استوری‌های متنی ذخیره‌شده روی همین دستگاه را حذف می‌کند.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('انصراف')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف همه'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _savingStoryChanges) return;
    setState(() => _savingStoryChanges = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setStringList('gapino_local_stories', const []);
      if (!saved) throw Exception('local story clear failed');
      if (mounted) setState(_localStories.clear);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('همهٔ استوری‌های محلی حذف شدند.')),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('حذف استوری‌ها ذخیره نشد؛ فهرست قبلی حفظ شد.')),
      );
    } finally {
      if (mounted) setState(() => _savingStoryChanges = false);
    }
  }

  Future<void> _toggleFollow(String handle) async {
    if (_savingFollowChanges) return;
    final wasFollowing = _following.contains(handle);
    setState(() {
      _savingFollowChanges = true;
      if (wasFollowing) {
        _following.remove(handle);
      } else {
        _following.add(handle);
      }
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setStringList(
        'gapino_you_me_following',
        _following.toList()..sort(),
      );
      if (!saved) throw Exception('following preference was not saved');
    } catch (_) {
      if (mounted) {
        setState(() {
          if (wasFollowing) {
            _following.add(handle);
          } else {
            _following.remove(handle);
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('تغییر دنبال‌کردن ذخیره نشد و به حالت قبلی برگشت.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _savingFollowChanges = false);
    }
  }

  Future<void> _clearFollowing() async {
    if (_following.isEmpty || _savingFollowChanges) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF21191E),
        title: const Text('پاک‌کردن فهرست دنبال‌شده‌ها؟',
          style: TextStyle(color: _gold)),
        content: const Text(
          'این کار فقط فهرست دنبال‌کردن ذخیره‌شده روی همین دستگاه را پاک می‌کند؛ '
          'هیچ حساب یا ارتباط آنلاینی تغییر نمی‌کند.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('پاک‌کردن فهرست'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _savingFollowChanges) return;
    final previous = Set<String>.from(_following);
    setState(() {
      _savingFollowChanges = true;
      _following.clear();
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setStringList(
        'gapino_you_me_following',
        const <String>[],
      );
      if (!saved) throw Exception('following list clear failed');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('فهرست دنبال‌شده‌های محلی پاک شد.'),
        ));
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _following
            ..clear()
            ..addAll(previous);
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('پاک‌سازی ذخیره نشد؛ فهرست قبلی بازیابی شد.'),
        ));
      }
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

  Widget _story(String label, Color color, {bool add = false, bool disabled = false}) => SizedBox(
    width: 72,
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: _savingStoryChanges || disabled ? null : () {
        if (add) {
          _createLocalStory();
          return;
        }
        showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: const Color(0xFF21191E),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: _gold.withValues(alpha: .45))),
            title: Text(add ? _myDisplayName : label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _gold, fontWeight: FontWeight.bold)),
            content: Container(
              height: 260,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [color.withValues(alpha: .65), const Color(0xFF171316)]),
              ),
              child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(add ? Icons.add_a_photo_outlined : Icons.auto_awesome,
                  color: Colors.white, size: 42),
                const SizedBox(height: 12),
                Text(add ? 'ایجاد استوری' : 'پیش‌نمایش استوری',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                if (!add && _localStories.contains(label))
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Text(label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.6))),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 18),
                  child: Text('نمایش و انتشار استوری پس از اتصال سرویس اجتماعی فعال می‌شود. ارسال و انتشار فیلم در گپینو غیرفعال است.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.6))),
              ])),
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(dialogContext),
              child: const Text('بستن'))],
          ),
        );
      },
      onLongPress: !_savingStoryChanges && !add && _localStories.contains(label)
          ? () => _editOrDeleteLocalStory(label)
          : null,
      child: Column(children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: color, width: 2.2)),
          child: CircleAvatar(
            radius: 25,
            backgroundColor: color.withValues(alpha: .22),
            child: Icon(add ? Icons.add : Icons.person, color: add ? _gold : Colors.white, size: 25),
          ),
        ),
        const SizedBox(height: 5),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, color: Colors.white70)),
      ]),
    ),
  );

  Widget _personCard(_SocialPerson person, {required bool channel}) {
    final followed = _following.contains(person.handle);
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
        CircleAvatar(radius: 27, backgroundColor: person.color.withValues(alpha: .25),
          child: Icon(person.icon, color: person.color, size: 28)),
        const SizedBox(width: 11),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(person.name, style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white, fontSize: 14)),
          Text(person.handle, textDirection: TextDirection.ltr,
            style: const TextStyle(color: _gold, fontSize: 10)),
          const SizedBox(height: 5),
          Text(person.bio, style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.5)),
          const SizedBox(height: 8),
          Row(children: [
            const Icon(Icons.people_alt_outlined, color: _gold, size: 14),
            const SizedBox(width: 4),
            Text('نمونه: ${person.followers} دنبال‌کننده', style: const TextStyle(color: Colors.white60, fontSize: 10)),
            const SizedBox(width: 10),
            const Icon(Icons.person_add_alt_1, color: _gold, size: 13),
            const SizedBox(width: 3),
            Text('نمونه: ${person.following} دنبال‌شونده', style: const TextStyle(color: Colors.white60, fontSize: 10)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: followed ? Colors.white70 : _gold,
                side: BorderSide(color: followed ? Colors.white24 : _gold),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: _savingFollowChanges ? null : () => _toggleFollow(person.handle),
              child: Text(_savingFollowChanges ? 'در حال ذخیره…' : (followed ? 'دنبال‌شده' : 'دنبال‌کردن')),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.photo_library_outlined, color: Colors.white30, size: 16),
            const SizedBox(width: 4),
            const Text('انتشار عکس غیرفعال', style: TextStyle(color: Colors.white38, fontSize: 10)),
            const SizedBox(width: 9),
            const Icon(Icons.videocam_off_outlined, color: Colors.white30, size: 16),
            const SizedBox(width: 4),
            const Text('ارسال فیلم ممنوع', style: TextStyle(color: Colors.white38, fontSize: 10)),
          ]),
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
            Text('استوری محلی • فهرست دنبال‌کردن محلی', style: TextStyle(color: Colors.white60, fontSize: 11)),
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
                    ? 'نام و معرفی از حساب آنلاین • استوری و دنبال‌کردن محلی'
                    : 'نسخهٔ ذخیره‌شدهٔ پروفایل • همگام‌سازی آنلاین تأیید نشده',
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
            _profileMetric(Icons.people_alt_outlined, '${_following.length}', 'دنبال‌شدهٔ محلی'),
            _profileMetric(Icons.auto_awesome_outlined, '${_localStories.length}/۳۰', 'استوری ذخیره‌شده روی دستگاه'),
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
            const Text('جست‌وجوی کاربر واقعی و گزارش تخلف',
              style: TextStyle(color: _gold, fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 5),
            const Text(
              'برای جلوگیری از گزارش اشتباه، فقط حسابی که از سرور با شمارهٔ معتبر پیدا شود قابل گزارش است. کارت‌ها و نام‌های نمونهٔ پایین صفحه قابل گزارش نیستند.',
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
                'می‌دانم این جست‌وجو فقط برای شماره‌ای است که خودم وارد می‌کنم.',
                style: TextStyle(color: Colors.white70, fontSize: 11),
              ),
              subtitle: const Text(
                'مخاطبان تلفن من خوانده یا بارگذاری نمی‌شوند. نتیجه فقط نشان می‌دهد شمارهٔ واردشده به حسابی در گپینو متصل است.',
                style: TextStyle(color: Colors.white45, fontSize: 10, height: 1.5),
              ),
              activeColor: _gold,
              controlAffinity: ListTileControlAffinity.leading,
            ),
            Row(children: [
              Expanded(child: TextField(
                controller: _lookupPhoneController,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                maxLength: 16,
                buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
                decoration: const InputDecoration(
                  hintText: 'شمارهٔ تلفن کاربر',
                  prefixIcon: Icon(Icons.phone_outlined, color: _gold),
                  counterText: '',
                ),
                onSubmitted: (_) => _lookupRemoteUser(),
              )),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'جست‌وجوی حساب آنلاین',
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
                  const Text('شناسهٔ حساب از سرور دریافت شده است',
                    style: TextStyle(color: Colors.white54, fontSize: 10)),
                ])),
                Wrap(spacing: 6, children: [
                  OutlinedButton.icon(
                    onPressed: _openingConversation ? null : _openConversationWithFoundUser,
                    icon: _openingConversation
                        ? const SizedBox(width: 14, height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.chat_bubble_outline, size: 16),
                    label: const Text('گفت‌وگو'),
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
          const Text('استوری‌ها', style: TextStyle(color: _gold, fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(width: 7),
          Text(
            _localStories.length >= 30 ? 'ظرفیت تکمیل • ۳۰/۳۰' : '${_localStories.length}/۳۰ محلی',
            style: TextStyle(
              color: _localStories.length >= 30 ? Colors.orangeAccent : Colors.white38,
              fontSize: 10,
              fontWeight: _localStories.length >= 30 ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          const Spacer(),
          if (_localStories.isNotEmpty)
            TextButton(
              onPressed: _savingStoryChanges ? null : _clearLocalStories,
              child: Text(
                _savingStoryChanges ? 'در حال ذخیره…' : 'پاک‌سازی',
                style: const TextStyle(color: Colors.white60, fontSize: 11),
              ),
            )
          else
            const Text('لحظه‌های تازه', style: TextStyle(color: Colors.white38, fontSize: 10)),
        ]),
        const SizedBox(height: 10),
        SizedBox(height: 86, child: ListView(scrollDirection: Axis.horizontal, children: [
          _story(
            _localStories.length >= 30 ? 'ظرفیت تکمیل' : (_myDisplayName == 'عضو گپینو' ? 'استوری من' : _myDisplayName),
            _gold,
            add: true,
            disabled: _localStories.length >= 30,
          ),
          _story('آوای باران', const Color(0xFFE45C83)),
          _story('آرمان‌نگر', const Color(0xFF5BA9D1)),
          _story('ماه‌چهر', const Color(0xFFB28AE8)),
          _story('باشگاه دانایی', const Color(0xFFD6AD55)),
          ..._localStories.map((story) => _story(story, _gold)),
        ])),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _surface.withValues(alpha: .94),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _gold.withValues(alpha: .28)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(child: Text('فهرست دنبال‌شده‌های من',
                style: TextStyle(color: _gold, fontWeight: FontWeight.bold, fontSize: 14))),
              Text('${_following.length} مورد محلی',
                style: const TextStyle(color: Colors.white54, fontSize: 10)),
              if (_following.isNotEmpty) ...[
                const SizedBox(width: 4),
                TextButton(
                  onPressed: _savingFollowChanges ? null : _clearFollowing,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('پاک‌سازی', style: TextStyle(fontSize: 10)),
                ),
              ],
            ]),
            const SizedBox(height: 7),
            if (_following.isEmpty)
              const Text('هنوز کسی را دنبال نکرده‌ای. با انتخاب «دنبال‌کردن» در پیج‌ها یا کانال‌ها، فهرستت اینجا نمایش داده می‌شود.',
                style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.6))
            else
              ...(_following.toList()..sort()).map((handle) {
                final matches = [..._people, ..._channels]
                    .where((person) => person.handle == handle).toList();
                final person = matches.isEmpty ? null : matches.first;
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 17,
                    backgroundColor: (person?.color ?? _gold).withValues(alpha: .2),
                    child: Icon(person?.icon ?? Icons.person_outline,
                      size: 17, color: person?.color ?? _gold),
                  ),
                  title: Text(person?.name ?? handle,
                    style: const TextStyle(color: Colors.white, fontSize: 12)),
                  subtitle: Text(handle, textDirection: TextDirection.ltr,
                    style: const TextStyle(color: Colors.white38, fontSize: 10)),
                  trailing: TextButton(
                    onPressed: _savingFollowChanges ? null : () => _toggleFollow(handle),
                    child: const Text('لغو دنبال‌کردن',
                      style: TextStyle(color: Colors.white60, fontSize: 10)),
                  ),
                );
              }),
            const Text('این فهرست فقط روی همین دستگاه نگهداری می‌شود.',
              style: TextStyle(color: Colors.white38, fontSize: 9)),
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
        Align(
          alignment: Alignment.centerRight,
          child: FilterChip(
            selected: _showFollowingOnly,
            onSelected: (selected) => setState(() => _showFollowingOnly = selected),
            avatar: Icon(
              _showFollowingOnly ? Icons.people_alt : Icons.people_outline,
              size: 17,
              color: _showFollowingOnly ? _surface : _gold,
            ),
            label: Text(_showFollowingOnly
                ? 'دنبال‌شده‌های محلی (${_following.length})'
                : 'فقط دنبال‌شده‌های محلی (${_following.length})'),
            selectedColor: _gold.withValues(alpha: .22),
            checkmarkColor: _gold,
            side: BorderSide(color: _gold.withValues(alpha: .35)),
          ),
        ),
        const SizedBox(height: 8),
        AnimatedBuilder(animation: _tabs, builder: (context, _) {
          final items = _tabs.index == 0 ? _people : _channels;
          final followedInCurrentTab = items
              .where((person) => _following.contains(person.handle))
              .length;
          final filtered = items.where((person) {
            if (_showFollowingOnly && !_following.contains(person.handle)) return false;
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
              child: Column(children: [
                Icon(
                  _showFollowingOnly && _searchQuery.isEmpty
                      ? Icons.person_add_alt_1_outlined
                      : Icons.search_off,
                  color: Colors.white38,
                  size: 30,
                ),
                const SizedBox(height: 8),
                Text(
                  _showFollowingOnly && _searchQuery.isEmpty
                      ? (_following.isNotEmpty && followedInCurrentTab == 0
                          ? 'در این زبانه مورد دنبال‌شده‌ای نداری؛ فهرستت را در زبانهٔ دیگر ببین.'
                          : 'هنوز موردی در فهرست دنبال‌شده‌ها نیست.')
                      : 'موردی با این عبارت پیدا نشد.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
                if (_showFollowingOnly || _searchQuery.isNotEmpty)
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      if (_showFollowingOnly)
                        TextButton(
                          onPressed: () => setState(() => _showFollowingOnly = false),
                          child: const Text('نمایش همهٔ موارد'),
                        ),
                      if (_searchQuery.isNotEmpty)
                        TextButton.icon(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          icon: const Icon(Icons.backspace_outlined, size: 14),
                          label: const Text('پاک‌کردن جست‌وجو'),
                        ),
                    ],
                  ),
              ]),
            );
          }
          return Column(children: filtered
              .map((person) => _personCard(person, channel: _tabs.index == 1))
              .toList());
        }),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: _red.withValues(alpha: .12), borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _red.withValues(alpha: .35))),
          child: const Text('این صفحه در حال حاضر پیش‌نمایش رابط کاربری است. فهرست دنبال‌کردن‌ها روی همین دستگاه ذخیره می‌شود و با ورود دوباره باقی می‌ماند؛ اما هنوز به حساب کاربری یا سرویس آنلاین همگام‌سازی نمی‌شود. استوری، کانال و پیج نیز هنوز به سرویس آنلاین متصل نیستند. انتشار عکس و فیلم در پیج‌ها و ارسال فیلم در گپینو غیرفعال است.',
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
