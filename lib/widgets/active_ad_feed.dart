import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/advertisement_service.dart';

const _adGold = Color(0xFFD6AD55);
const _adPanel = Color(0xFF1A1416);

class ActiveAdFeed extends StatefulWidget {
  const ActiveAdFeed({super.key});

  @override
  State<ActiveAdFeed> createState() => _ActiveAdFeedState();
}

class _ActiveAdFeedState extends State<ActiveAdFeed> {
  List<Map<String, dynamic>> _ads = [];
  Map<String, String> _images = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final ads = await AdvertisementService.instance.activeAdvertisements();
      final images = <String, String>{};
      for (final ad in ads) {
        final reference = ad['image_url']?.toString();
        if (reference == null || reference.isEmpty) continue;
        try {
          images[ad['id'].toString()] =
              await AdvertisementService.instance.resolveAdvertisementImageUrl(reference);
        } catch (_) {
          // Text-only ads remain visible if an optional image is unavailable.
        }
      }
      if (!mounted) return;
      setState(() {
        _ads = ads;
        _images = images;
      });
    } catch (_) {
      // An optional feed must not break the home dashboard.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openDestination(String? raw) async {
    if (raw == null || raw.trim().isEmpty) return;
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('نشانی مقصد آگهی معتبر نیست.')),
      );
      return;
    }
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('باز کردن نشانی آگهی ممکن نشد.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _ads.isEmpty) return const SizedBox.shrink();
    final accent = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 4),
          child: Row(
            children: [
              Icon(Icons.campaign_outlined, color: accent),
              const SizedBox(width: 8),
              Text(
                'تبلیغات فعال',
                style: TextStyle(color: accent, fontSize: 18, fontWeight: FontWeight.w900),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'به‌روزرسانی تبلیغات',
                onPressed: _load,
                icon: Icon(Icons.refresh, color: accent),
              ),
            ],
          ),
        ),
        ..._ads.map((ad) {
          final image = _images[ad['id'].toString()];
          final destination = ad['destination_url']?.toString();
          return Card(
            color: _adPanel,
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (image != null)
                  Image.network(
                    image,
                    width: double.infinity,
                    height: 176,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              (ad['title'] ?? 'آگهی').toString(),
                              style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 17),
                            ),
                          ),
                          const Text('تبلیغ', style: TextStyle(color: Colors.white38, fontSize: 10)),
                        ],
                      ),
                      if ((ad['category'] ?? '').toString().trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(ad['category'].toString(), style: const TextStyle(color: Colors.white54, fontSize: 11)),
                      ],
                      if ((ad['description'] ?? '').toString().trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(ad['description'].toString(), style: const TextStyle(color: Colors.white70, height: 1.6)),
                      ],
                      if ((ad['contact_details'] ?? '').toString().trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text('راه ارتباطی: \${ad['contact_details']}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                      ],
                      if (destination != null && destination.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton.icon(
                            onPressed: () => _openDestination(destination),
                            icon: const Icon(Icons.open_in_new, size: 16),
                            label: const Text('مشاهده آگهی'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}
