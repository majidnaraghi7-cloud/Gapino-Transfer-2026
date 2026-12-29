import 'dart:async';
import '../theme/gapino_theme.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/supabase_advertisement_service.dart';

class PromotedAdvertisementsSection extends StatefulWidget {
  const PromotedAdvertisementsSection({super.key});
  @override
  State<PromotedAdvertisementsSection> createState() => _PromotedAdvertisementsSectionState();
}

class _PromotedAdvertisementsSectionState extends State<PromotedAdvertisementsSection> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _loadAdvertisements();
  }

  Future<List<Map<String, dynamic>>> _loadAdvertisements() async {
    final service = SupabaseAdvertisementService.instance;
    final rows = await service.activeAdvertisements(placement: 'feed');
    for (final row in rows) {
      final id = row['id']?.toString();
      if (id != null && id.isNotEmpty) unawaited(service.trackEvent(id, 'impression'));
    }
    return rows;
  }

  Future<void> _open(String? raw, String campaignId) async {
    if (raw == null || raw.isEmpty) return;
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.scheme != 'https') return;
    await SupabaseAdvertisementService.instance.trackEvent(campaignId, 'click');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _future,
    builder: (context, snapshot) {
      final rows = snapshot.data ?? const <Map<String, dynamic>>[];
      if (rows.isEmpty) return const SizedBox.shrink();
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, 8),
          child: Row(children: [
            Icon(Icons.campaign, color: GapinoPalette.gold),
            SizedBox(width: 8),
            Text('پیشنهادهای ویژه', style: TextStyle(
              color: GapinoPalette.gold, fontWeight: FontWeight.bold, fontSize: 18,
            )),
          ]),
        ),
        SizedBox(
          height: 190,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            scrollDirection: Axis.horizontal,
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final ad = rows[index]['business_advertisements'];
              if (ad is! Map) return const SizedBox.shrink();
              final image = ad['image_url']?.toString() ?? '';
              final destination = ad['destination_url']?.toString();
              final campaignId = rows[index]['id']?.toString() ?? '';
              return SizedBox(
                width: 250,
                child: Card(
                  color: GapinoPalette.panel,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                    side: const BorderSide(color: Color(0x55D6AD55)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _open(destination, campaignId),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (image.startsWith('https://'))
                        Image.network(image, height: 112, width: double.infinity, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox(height: 112, child: Center(child: Icon(Icons.storefront)))),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(ad['title']?.toString() ?? 'کسب‌وکار', maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: GapinoPalette.gold, fontWeight: FontWeight.bold)),
                          Text(ad['description']?.toString() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: Colors.white70)),
                          const Text('آگهی', style: TextStyle(fontSize: 10, color: Colors.white38)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              );
            },
          ),
        ),
      ]);
    },
  );
}
