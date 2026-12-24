import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';

/// Offline-first advertising entry point. Drafts stay on this device until
/// the account and API are connected; no payment or publication is implied.
class AdvertisingOfflineHub extends StatefulWidget {
  const AdvertisingOfflineHub({super.key, required this.reason});
  final String reason;

  @override
  State<AdvertisingOfflineHub> createState() => _AdvertisingOfflineHubState();
}

class _AdvertisingOfflineHubState extends State<AdvertisingOfflineHub> {
  static const _gold = Color(0xFFFFC857);
  static const _panel = Color(0xFF24171D);
  List<Map<String, dynamic>> _drafts = [];
  bool _loading = true;
  bool _draftStorageIssue = false;
  bool _accountReloadScheduled = false;
  late String _activeDraftsKey;

  String get _draftsKey {
    final userId = ApiService.instance.currentUser?['id']?.toString();
    return userId == null || userId.isEmpty
        ? 'gapino_ad_drafts_guest'
        : 'gapino_ad_drafts_$userId';
  }

  @override
  void initState() {
    super.initState();
    _activeDraftsKey = _draftsKey;
    _loadDrafts(_activeDraftsKey);
  }

  Future<void> _loadDrafts(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      var loaded = <Map<String, dynamic>>[];
      var storageIssue = false;
      if (raw != null) {
        try {
          loaded = (jsonDecode(raw) as List)
              .map((e) => Map<String, dynamic>.from(e as Map)).toList();
        } catch (_) {
          // Preserve the damaged value for recovery rather than silently
          // replacing it with an empty list on the next save.
          storageIssue = true;
        }
      }
      if (!mounted || key != _activeDraftsKey || key != _draftsKey) return;
      setState(() {
        _drafts = loaded;
        _draftStorageIssue = storageIssue;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || key != _activeDraftsKey || key != _draftsKey) return;
      setState(() {
        _draftStorageIssue = true;
        _loading = false;
      });
    }
  }

  void _scheduleAccountReloadIfNeeded() {
    if (_draftsKey == _activeDraftsKey || _accountReloadScheduled) return;
    _accountReloadScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _accountReloadScheduled = false;
      if (!mounted) return;
      final nextKey = _draftsKey;
      if (nextKey == _activeDraftsKey) return;
      setState(() {
        _activeDraftsKey = nextKey;
        _drafts = [];
        _draftStorageIssue = false;
        _loading = true;
      });
      _loadDrafts(nextKey);
    });
  }

  Future<void> _draftSaveQueue = Future<void>.value();

  Future<bool> _saveDraft(Map<String, dynamic> draft) {
    // Serialize writes so two quick submissions cannot overwrite each other's
    // locally persisted drafts using the same stale in-memory snapshot.
    final operation = _draftSaveQueue
        .catchError((_) {})
        .then((_) => _persistDraft(draft));
    _draftSaveQueue = operation.then<void>((_) {}).catchError((_) {});
    return operation;
  }

  Future<bool> _persistDraft(Map<String, dynamic> draft) async {
    // Never carry drafts loaded for one account into another account's bucket.
    final ownerKey = _activeDraftsKey;
    if (ownerKey != _draftsKey || _draftStorageIssue) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || ownerKey != _activeDraftsKey || ownerKey != _draftsKey) {
        return false;
      }
      final nextDrafts = [draft, ..._drafts];
      // SharedPreferences reports whether the write reached its backing store.
      // Never show a draft as saved when persistence was rejected.
      final persisted = await prefs.setString(ownerKey, jsonEncode(nextDrafts));
      if (!persisted ||
          !mounted ||
          ownerKey != _activeDraftsKey ||
          ownerKey != _draftsKey) {
        return false;
      }
      setState(() => _drafts = nextDrafts);
      return true;
    } catch (_) {
      // Storage failures are surfaced to the caller as an unsuccessful save.
      return false;
    }
  }

  Future<void> _deleteDraft(String createdAt) async {
    final ownerKey = _activeDraftsKey;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('حذف پیش‌نویس'),
        content: const Text('این پیش‌نویس فقط از حافظه همین گوشی حذف می‌شود. ادامه می‌دهی؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف پیش‌نویس'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (ownerKey != _activeDraftsKey || ownerKey != _draftsKey) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('حساب کاربری تغییر کرده است؛ حذف انجام نشد.')),
      );
      return;
    }

    final operation = _draftSaveQueue.catchError((_) {}).then((_) async {
      if (!mounted || ownerKey != _activeDraftsKey || ownerKey != _draftsKey) {
        return false;
      }
      try {
        final prefs = await SharedPreferences.getInstance();
        if (!mounted || ownerKey != _activeDraftsKey || ownerKey != _draftsKey) {
          return false;
        }
        final nextDrafts = _drafts
            .where((draft) => draft['created_at']?.toString() != createdAt)
            .toList();
        if (nextDrafts.length == _drafts.length) return false;
        final persisted = await prefs.setString(ownerKey, jsonEncode(nextDrafts));
        if (!persisted ||
            !mounted ||
            ownerKey != _activeDraftsKey ||
            ownerKey != _draftsKey) {
          return false;
        }
        setState(() => _drafts = nextDrafts);
        return true;
      } catch (_) {
        return false;
      }
    });
    _draftSaveQueue = operation.then<void>((_) {}).catchError((_) {});
    final deleted = await operation;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(deleted
              ? 'پیش‌نویس حذف شد.'
              : 'حذف پیش‌نویس انجام نشد؛ دوباره تلاش کن.'),
        ),
      );
    }
  }

  Future<void> _newAd() async {
    // Bind the form to the account that opened it. A session switch while the
    // bottom sheet is visible must not move its contents into another account.
    final formOwnerKey = _activeDraftsKey;
    final title = TextEditingController();
    final description = TextEditingController();
    final image = TextEditingController();
    int duration = 24;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _panel,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, refresh) => Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(context).viewInsets.bottom + 22),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(9)))),
              const SizedBox(height: 18),
              const Text('ثبت پیش‌نویس آگهی', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: _gold)),
              const SizedBox(height: 14),
              TextField(controller: title, maxLength: 120, decoration: const InputDecoration(labelText: 'عنوان آگهی')),
              const SizedBox(height: 10),
              TextField(controller: description, maxLines: 3, maxLength: 1200, decoration: const InputDecoration(labelText: 'شرح آگهی یا فرصت شغلی')),
              const SizedBox(height: 10),
              TextField(controller: image, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'لینک تصویر آگهی (الزامی؛ HTTPS)')),
              const SizedBox(height: 12),
              const Text('مدت پیشنهادی نمایش', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [12, 24, 36].map((h) => ChoiceChip(
                label: Text('$h ساعت'), selected: duration == h,
                onSelected: (_) => refresh(() => duration = h),
              )).toList()),
              const SizedBox(height: 12),
              const Text('این مورد فعلاً فقط روی گوشی ذخیره می‌شود؛ انتشار و پرداخت پس از اتصال حساب و سرور انجام خواهد شد.', style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.7)),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () {
                  if (title.text.trim().isEmpty ||
                      description.text.trim().isEmpty ||
                      image.text.trim().isEmpty) {
                    ScaffoldMessenger.of(sheetContext).showSnackBar(
                      const SnackBar(
                        content: Text('عنوان، توضیح و لینک تصویر HTTPS را تکمیل کنید.'),
                      ),
                    );
                    return;
                  }
                  Navigator.pop(sheetContext, true);
                },
                icon: const Icon(Icons.save_outlined), label: const Text('ذخیره پیش‌نویس'),
              ),
            ]),
          ),
        ),
      ),
    );
    if (ok == true) {
      if (!mounted ||
          formOwnerKey != _activeDraftsKey ||
          formOwnerKey != _draftsKey) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('حساب کاربری هنگام تکمیل فرم تغییر کرده است؛ پیش‌نویس ذخیره نشد.'),
            ),
          );
        }
        title.dispose();
        description.dispose();
        image.dispose();
        return;
      }
      final imageUrl = image.text.trim();
      final imageUri = imageUrl.isEmpty ? null : Uri.tryParse(imageUrl);
      if (imageUrl.isNotEmpty &&
          (imageUri == null || imageUri.scheme != 'https' ||
           imageUri.host.isEmpty || imageUri.userInfo.isNotEmpty ||
           imageUrl.length > 2048)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('نشانی تصویر باید HTTPS معتبر باشد.')),
          );
        }
        title.dispose(); description.dispose(); image.dispose();
        return;
      }
      final saved = await _saveDraft({
        'title': title.text.trim(), 'description': description.text.trim(),
        'image_url': imageUrl, 'duration_hours': duration,
        'created_at': DateTime.now().toIso8601String(), 'status': 'draft',
      });
      if (mounted) {
        final message = saved
            ? 'پیش‌نویس آگهی روی گوشی ذخیره شد.'
            : 'حساب کاربری تغییر کرده است؛ پیش‌نویس ذخیره نشد. دوباره تلاش کنید.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    }
    title.dispose(); description.dispose(); image.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _scheduleAccountReloadIfNeeded();
    return Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: const Color(0xFF100D16),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF713039), Color(0xFF382128), Color(0xFF171116)]),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: _gold.withValues(alpha: .42)),
                boxShadow: [BoxShadow(color: const Color(0xFFE0444F).withValues(alpha: .16), blurRadius: 28, offset: const Offset(0, 12))],
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(width: 48, height: 48, decoration: BoxDecoration(shape: BoxShape.circle, color: _gold.withValues(alpha: .16), border: Border.all(color: _gold.withValues(alpha: .4))), child: const Icon(Icons.campaign_rounded, color: _gold, size: 26)),
                  const SizedBox(width: 12),
                  const Expanded(child: Text('مرکز تبلیغات گپینو', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _gold))),
                ]),
                const SizedBox(height: 12),
                const Text('تبلیغ تصویری، معرفی کسب‌وکار و انتشار فرصت‌های شغلی در فضای گپینو.', style: TextStyle(color: Colors.white, height: 1.8)),
                const SizedBox(height: 12),
                Container(padding: const EdgeInsets.all(11), decoration: BoxDecoration(color: Colors.black.withValues(alpha: .18), borderRadius: BorderRadius.circular(14)), child: Text(widget.reason, style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.7))),
              ]),
            ),
            const SizedBox(height: 18),
            const Text('بسته‌های زمانی تبلیغات', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _gold)),
            const SizedBox(height: 10),
            _durationCard(12, 'نمایش کوتاه', 'مناسب اطلاع‌رسانی سریع'),
            _durationCard(24, 'نمایش روزانه', 'برای معرفی خدمات و پیشنهادها'),
            _durationCard(36, 'نمایش گسترده', 'فرصت بیشتر برای دیده‌شدن'),
            const SizedBox(height: 8),
            const Text('تعرفه هر بازه توسط مدیر در پنل مدیریت تعیین می‌شود؛ در این حالت آفلاین مبلغی حدس زده یا دریافت نمی‌شود.', style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.7)),
            const SizedBox(height: 18),
            FilledButton.icon(onPressed: _newAd, icon: const Icon(Icons.add_photo_alternate_outlined), label: const Text('ثبت آگهی جدید')),
            const SizedBox(height: 22),
            Row(children: [
              const Expanded(child: Text('پیش‌نویس‌های ذخیره‌شده', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
              Text('${_drafts.length} مورد', style: const TextStyle(color: _gold, fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 10),
            if (_loading) const Center(child: CircularProgressIndicator())
            else if (_draftStorageIssue) Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.orange.withValues(alpha: .08), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.orangeAccent.withValues(alpha: .3))),
              child: Row(children: [
                const Expanded(child: Text('ذخیره‌سازی پیش‌نویس‌ها خوانده نشد یا داده‌ای آسیب‌دیده است؛ اطلاعات قبلی حذف نشده‌اند.', style: TextStyle(color: Colors.orangeAccent, fontSize: 12, height: 1.6))),
                IconButton(onPressed: () { setState(() { _loading = true; _draftStorageIssue = false; }); _loadDrafts(_activeDraftsKey); }, icon: const Icon(Icons.refresh_rounded, color: Colors.orangeAccent), tooltip: 'تلاش دوباره'),
              ]),
            )
            else if (_drafts.isEmpty) Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white10)), child: const Center(child: Text('هنوز پیش‌نویسی ثبت نشده است.', style: TextStyle(color: Colors.white60))))
            else ..._drafts.map((ad) => Container(
              margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(18), border: Border.all(color: _gold.withValues(alpha: .18))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(
                      ad['title']?.toString() ?? 'بدون عنوان',
                      style: const TextStyle(fontWeight: FontWeight.w800, color: _gold),
                    ),
                  ),
                  IconButton(
                    tooltip: 'حذف پیش‌نویس',
                    visualDensity: VisualDensity.compact,
                    onPressed: _loading
                        ? null
                        : () => _deleteDraft(ad['created_at']?.toString() ?? ''),
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.white60),
                  ),
                ]),
                const SizedBox(height: 5),
                Text(ad['description']?.toString() ?? '', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.6)),
                const SizedBox(height: 8),
                Text('${ad['duration_hours']} ساعت • پیش‌نویس محلی', style: const TextStyle(color: Colors.white54, fontSize: 11)),
              ]),
            )),
          ],
        ),
      ),
    ),
    );
  }

  Widget _durationCard(int hours, String title, String subtitle) => Container(
    margin: const EdgeInsets.only(bottom: 9), padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
    decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(17), border: Border.all(color: _gold.withValues(alpha: .16))),
    child: Row(children: [
      Container(width: 43, height: 43, decoration: BoxDecoration(color: _gold.withValues(alpha: .12), borderRadius: BorderRadius.circular(13)), child: Center(child: Text('$hours', style: const TextStyle(color: _gold, fontWeight: FontWeight.w900)))),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 11)),
      ])),
      const Text('تعرفه مدیر', style: TextStyle(color: _gold, fontSize: 11, fontWeight: FontWeight.w700)),
    ]),
  );
}
