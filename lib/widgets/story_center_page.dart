import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/gapino_backend.dart';
import '../services/story_service.dart';
import 'online_account_page.dart';

const _storyPanel = Color(0xFF21171A);

class _CachedMediaUrl {
  const _CachedMediaUrl(this.future, this.expiresAt);
  final Future<String> future;
  final DateTime expiresAt;
}

class StoryCenterPage extends StatefulWidget {
  const StoryCenterPage({super.key});

  @override
  State<StoryCenterPage> createState() => _StoryCenterPageState();
}

class _StoryCenterPageState extends State<StoryCenterPage> {
  final _body = TextEditingController();
  final _picker = ImagePicker();
  Uint8List? _selectedImage;
  String? _selectedExtension;
  String? _selectedContentType;
  final Map<String, _CachedMediaUrl> _mediaUrlCache = {};
  List<Map<String, dynamic>> _stories = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (GapinoBackend.currentUser == null) {
      if (mounted) setState(() {
        _stories = [];
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await StoryService.instance.feed();
      if (mounted) setState(() => _stories = rows);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickImage() async {
    if (_sending) return;
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final dot = file.name.lastIndexOf('.');
      var extension = dot < 0 ? '' : file.name.substring(dot + 1).toLowerCase();
      const contentTypes = {
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'webp': 'image/webp',
      };
      final mimeType = file.mimeType?.toLowerCase();
      if (mimeType == 'image/jpeg') extension = extension == 'jpeg' ? 'jpeg' : 'jpg';
      if (mimeType == 'image/png') extension = 'png';
      if (mimeType == 'image/webp') extension = 'webp';
      final contentType = contentTypes[extension];
      if (contentType == null) {
        throw const FormatException('لطفاً تصویر JPG، PNG یا WebP انتخاب کن.');
      }
      if (bytes.isEmpty || bytes.length > 15 * 1024 * 1024) {
        throw const FormatException('حجم تصویر باید حداکثر ۱۵ مگابایت باشد.');
      }
      if (!mounted) return;
      setState(() {
        _selectedImage = bytes;
        _selectedExtension = extension;
        _selectedContentType = contentType;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _publish() async {
    final text = _body.text.trim();
    if ((text.isEmpty && _selectedImage == null) || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    String? uploadedPath;
    var storyCreated = false;
    try {
      if (_selectedImage != null) {
        uploadedPath = await StoryService.instance.uploadImageBytes(
          bytes: _selectedImage!,
          extension: _selectedExtension!,
          contentType: _selectedContentType!,
        );
      }
      await StoryService.instance.createStory(
        body: text,
        mediaPath: uploadedPath,
      );
      storyCreated = true;
      _body.clear();
      if (mounted) {
        setState(() {
          _selectedImage = null;
          _selectedExtension = null;
          _selectedContentType = null;
        });
      }
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('استوری شما تا ۲۴ ساعت منتشر شد.')),
        );
      }
    } catch (e) {
      if (uploadedPath != null && !storyCreated) {
        try {
          await StoryService.instance.deleteUploadedImage(uploadedPath);
        } catch (_) {
          // Keep the original publish error visible; orphan cleanup is handled
          // separately by the backend maintenance function.
        }
      }
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<String> _mediaUrlFor(String path) {
    final now = DateTime.now();
    final cached = _mediaUrlCache[path];
    if (cached != null && cached.expiresAt.isAfter(now)) return cached.future;

    late final Future<String> request;
    request = StoryService.instance.signedMediaUrl(path).then(
      (url) => url,
      onError: (Object error, StackTrace stack) {
        if (identical(_mediaUrlCache[path]?.future, request)) {
          _mediaUrlCache.remove(path);
        }
        Error.throwWithStackTrace(error, stack);
      },
    );
    _mediaUrlCache[path] = _CachedMediaUrl(
      request,
      now.add(const Duration(minutes: 12)),
    );
    return request;
  }

  Widget finalMediaWidget(dynamic rawPath) {
    final path = rawPath?.toString() ?? '';
    if (path.isEmpty) return const SizedBox.shrink();
    return FutureBuilder<String>(
      future: _mediaUrlFor(path),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text('تصویر این استوری در دسترس نیست.',
                style: TextStyle(color: Colors.white54, fontSize: 12)),
          );
        }
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(
              aspectRatio: 4 / 5,
              child: Image.network(
                snapshot.data!,
                width: double.infinity,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : const ColoredBox(
                        color: Color(0xFF171114),
                        child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                errorBuilder: (context, error, stack) => const ColoredBox(
                  color: Color(0xFF171114),
                  child: Center(
                    child: Text(
                      'بارگذاری تصویر ناموفق بود.',
                      style: TextStyle(color: Colors.white54),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _delete(String id) async {
    try {
      await StoryService.instance.deleteStory(id);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حذف استوری انجام نشد: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    if (GapinoBackend.currentUser == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, color: accent, size: 44),
              const SizedBox(height: 12),
              const Text(
                'برای دیدن و انتشار استوری‌ها ابتدا وارد حساب آنلاین گپینو شو.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, height: 1.7),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () async {
                  await Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const Scaffold(
                      body: SafeArea(child: OnlineAccountPage()),
                    ),
                  ));
                  if (!mounted) return;
                  await _load();
                },
                icon: const Icon(Icons.login),
                label: const Text('ورود به حساب'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
        children: [
          Text(
            'استوری‌های گپینو',
            style: TextStyle(
              color: accent,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'لحظه‌ها و پیام‌های کوتاه؛ استوری‌ها پس از ۲۴ ساعت ناپدید می‌شوند.',
            style: TextStyle(color: Colors.white70, height: 1.6),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _storyPanel,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'استوری تازه',
                  style: TextStyle(color: accent, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _body,
                  minLines: 2,
                  maxLines: 5,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    hintText: 'چه چیزی دوست داری با دیگران به اشتراک بگذاری؟',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _sending ? null : _pickImage,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(_selectedImage == null ? 'انتخاب عکس از گالری' : 'تغییر عکس انتخاب‌شده'),
                ),
                if (_selectedImage != null) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.memory(
                      _selectedImage!,
                      height: 190,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: _sending
                          ? null
                          : () => setState(() {
                                _selectedImage = null;
                                _selectedExtension = null;
                                _selectedContentType = null;
                              }),
                      icon: const Icon(Icons.close),
                      label: const Text('حذف عکس انتخاب‌شده'),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _sending ? null : _publish,
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add_circle_outline),
                  label: Text(_sending ? 'در حال انتشار…' : 'انتشار استوری ۲۴ ساعته'),
                ),
                const SizedBox(height: 4),
                const Text(
                  'انتشار عکس و متن با بارگذاری امن در فضای خصوصی انجام می‌شود؛ ویدئو در نسخه بعدی اضافه خواهد شد.',
                  style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'استوری‌های تازه',
                  style: TextStyle(color: accent, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                onPressed: _loading ? null : _load,
                icon: Icon(Icons.refresh, color: accent),
                tooltip: 'به‌روزرسانی',
              ),
            ],
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(_error!, style: const TextStyle(color: Color(0xFFFF8A80))),
            ),
          if (!_loading && _stories.isEmpty && _error == null)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: _storyPanel,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Text(
                'هنوز استوری فعالی وجود ندارد. اولین استوری را منتشر کن.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70),
              ),
            ),
          ..._stories.map((story) {
            final author = story['author'] is Map
                ? Map<String, dynamic>.from(story['author'] as Map)
                : <String, dynamic>{};
            final own = story['author_id'] == GapinoBackend.currentUser?.id;
            final name = (author['display_name'] ?? author['username'] ?? 'کاربر گپینو').toString();
            final created = DateTime.tryParse(story['created_at']?.toString() ?? '');
            final expiry = DateTime.tryParse(story['expires_at']?.toString() ?? '');
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _storyPanel,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: accent.withValues(alpha: 0.18)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Color(0xFF5A1B2A),
                        child: Icon(Icons.person, color: accent),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                            Text(
                              created == null ? 'استوری تازه' : 'انتشار: ${created.toLocal()}',
                              style: const TextStyle(color: Colors.white54, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      if (own)
                        IconButton(
                          onPressed: () => _delete(story['id'].toString()),
                          icon: const Icon(Icons.delete_outline, color: Colors.white54),
                          tooltip: 'حذف استوری',
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  finalMediaWidget(story['media_path']),
                  if ((story['body'] ?? '').toString().trim().isNotEmpty)
                    Text(
                      (story['body'] ?? '').toString(),
                      style: const TextStyle(fontSize: 15, height: 1.8),
                    ),
                  if (expiry != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'انقضا: ${expiry.toLocal()}',
                        style: const TextStyle(color: Colors.white38, fontSize: 10),
                      ),
                    ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
