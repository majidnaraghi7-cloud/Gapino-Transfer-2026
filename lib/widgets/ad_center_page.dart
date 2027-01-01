import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/advertisement_service.dart';
import '../services/gapino_backend.dart';

const _panel = Color(0xFF1A1416);

class AdCenterPage extends StatefulWidget {
  const AdCenterPage({super.key});

  @override
  State<AdCenterPage> createState() => _AdCenterPageState();
}

class _AdCenterPageState extends State<AdCenterPage> {
  final title = TextEditingController();
  final description = TextEditingController();
  final category = TextEditingController(text: 'عمومی');
  final contact = TextEditingController();
  final picker = ImagePicker();
  Uint8List? selectedImage;
  String? selectedImageExtension;
  String? selectedImageContentType;

  List<Map<String, dynamic>> packages = [];
  List<Map<String, dynamic>> ads = [];
  List<Map<String, dynamic>> campaigns = [];
  Map<String, String> adImageUrls = {};
  String? selected;
  String? error;
  bool loading = true;
  bool sending = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => loading = true);
    try {
      final availablePackages = await AdvertisementService.instance.activePackages();
      final signedIn = GapinoBackend.currentUser != null;
      final myAds = signedIn
          ? await AdvertisementService.instance.myAdvertisements()
          : <Map<String, dynamic>>[];
      final myCampaigns = signedIn
          ? await AdvertisementService.instance.myCampaigns()
          : <Map<String, dynamic>>[];
      final resolvedImages = <String, String>{};
      for (final ad in myAds) {
        final imageReference = ad['image_url']?.toString();
        if (imageReference == null || imageReference.isEmpty) continue;
        try {
          resolvedImages[ad['id'].toString()] =
              await AdvertisementService.instance.resolveAdvertisementImageUrl(imageReference);
        } catch (_) {
          // Keep the ad visible even if its optional image cannot be resolved.
        }
      }
      if (!mounted) return;
      setState(() {
        packages = availablePackages;
        ads = myAds;
        campaigns = myCampaigns;
        adImageUrls = resolvedImages;
        selected = availablePackages.isEmpty
            ? null
            : (availablePackages.any((entry) => entry['id'].toString() == selected)
                ? selected
                : availablePackages.first['id'].toString());
        error = null;
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String money(dynamic value) {
    final amount = value is num ? value.toInt() : int.tryParse('$value') ?? 0;
    return amount.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => ',',
        ) +
        ' ریال';
  }

  Future<void> pickImage() async {
    if (sending) return;
    try {
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      var extension = file.name.contains('.')
          ? file.name.split('.').last.toLowerCase()
          : '';
      final mime = file.mimeType?.toLowerCase();
      if (mime == 'image/jpeg') extension = 'jpg';
      if (mime == 'image/png') extension = 'png';
      if (mime == 'image/webp') extension = 'webp';
      const types = {
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'webp': 'image/webp',
      };
      final contentType = types[extension];
      if (contentType == null) {
        throw const FormatException('لطفاً تصویر JPG، PNG یا WebP انتخاب کن.');
      }
      if (bytes.isEmpty || bytes.length > 10 * 1024 * 1024) {
        throw const FormatException('حجم تصویر باید حداکثر ۱۰ مگابایت باشد.');
      }
      if (!mounted) return;
      setState(() {
        selectedImage = bytes;
        selectedImageExtension = extension;
        selectedImageContentType = contentType;
        error = null;
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> submit() async {
    if (GapinoBackend.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ابتدا وارد حساب آنلاین شو.')),
      );
      return;
    }
    if (title.text.trim().length < 3 ||
        description.text.trim().isEmpty ||
        category.text.trim().isEmpty ||
        selectedImage == null ||
        selected == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('عنوان، توضیحات، دسته‌بندی، تصویر آگهی و بسته را کامل کن.')),
      );
      return;
    }

    setState(() => sending = true);
    String? uploadedImagePath;
    var advertisementCreated = false;
    try {
      final package = packages.firstWhere((entry) => entry['id'].toString() == selected);
      if (selectedImage != null) {
        uploadedImagePath = await AdvertisementService.instance.uploadAdvertisementImage(
          bytes: selectedImage!,
          extension: selectedImageExtension!,
          contentType: selectedImageContentType!,
        );
      }
      final adId = await AdvertisementService.instance.submitAdvertisement(
        title: title.text,
        description: description.text,
        category: category.text,
        imageUrl: uploadedImagePath,
        contactDetails: contact.text.trim().isEmpty ? null : contact.text.trim(),
      );
      advertisementCreated = true;
      try {
        await AdvertisementService.instance.createCampaign(
          advertisementId: adId,
          package: package,
        );
      } catch (e) {
        throw StateError(
          'آگهی به‌صورت پیش‌نویس ذخیره شد، اما ساخت کمپین کامل نشد. '
          'از بخش آگهی‌های من وضعیت را بررسی کن. جزئیات: $e',
        );
      }
      await AdvertisementService.instance.submitForReview(adId);
      if (!mounted) return;
      title.clear();
      description.clear();
      contact.clear();
      selectedImage = null;
      selectedImageExtension = null;
      selectedImageContentType = null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('آگهی برای بررسی مدیر ارسال شد. پس از تأیید، دکمه پرداخت فعال می‌شود.')),
      );
      await load();
    } catch (e) {
      if (uploadedImagePath != null && !advertisementCreated) {
        try {
          await AdvertisementService.instance.deleteUploadedAdvertisementImage(uploadedImagePath);
        } catch (_) {
          // Keep the original submission error visible.
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ثبت درخواست ناموفق بود: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> resumeDraftSubmission(Map<String, dynamic> ad) async {
    if (sending) return;
    setState(() => sending = true);
    try {
      final adId = ad['id'].toString();
      final existingCampaign = campaigns.where(
        (entry) => entry['advertisement_id'] == ad['id'],
      );
      if (existingCampaign.isEmpty) {
        if (selected == null) {
          throw const FormatException('برای تکمیل آگهی، ابتدا یک بسته فعال انتخاب کن.');
        }
        final package = packages.firstWhere(
          (entry) => entry['id'].toString() == selected,
        );
        await AdvertisementService.instance.createCampaign(
          advertisementId: adId,
          package: package,
        );
      }
      await AdvertisementService.instance.submitForReview(adId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('آگهی تکمیل و برای بررسی مدیر ارسال شد.')),
      );
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تکمیل ثبت آگهی انجام نشد: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> payCampaign(Map<String, dynamic> campaign) async {
    if (sending) return;
    setState(() => sending = true);
    try {
      final checkout = await AdvertisementService.instance.createCampaignCheckout(
        campaign['id'].toString(),
      );
      final uri = Uri.parse(checkout['redirect_url'].toString());
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('باز کردن صفحه پرداخت زیبال ممکن نشد.');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('پرداخت را در زیبال تکمیل کن؛ سپس وضعیت کمپین را به‌روزرسانی کن.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('شروع یا ادامه پرداخت تبلیغ ناموفق بود: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    category.dispose();
    contact.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return ListView(
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        Padding(
          padding: const EdgeInsets.all(18),
          child: Text(
            'مرکز تبلیغات گپینو',
            style: TextStyle(color: accent, fontSize: 24, fontWeight: FontWeight.w900),
          ),
        ),
        if (loading) const LinearProgressIndicator(),
        if (error != null)
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Text(error!))),
        Card(
          color: _panel,
          margin: const EdgeInsets.all(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: Text('مشخصات آگهی', style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
                ),
                TextField(controller: title, decoration: const InputDecoration(labelText: 'عنوان آگهی / کسب‌وکار')),
                TextField(controller: description, maxLines: 3, decoration: const InputDecoration(labelText: 'توضیحات')),
                TextField(controller: category, decoration: const InputDecoration(labelText: 'دسته‌بندی')),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: sending ? null : pickImage,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(selectedImage == null ? 'انتخاب تصویر آگهی از گالری' : 'تغییر تصویر انتخاب‌شده'),
                ),
                if (selectedImage != null) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      selectedImage!,
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: sending ? null : () => setState(() {
                        selectedImage = null;
                        selectedImageExtension = null;
                        selectedImageContentType = null;
                      }),
                      icon: const Icon(Icons.close),
                      label: const Text('حذف تصویر انتخاب‌شده'),
                    ),
                  ),
                ],
                TextField(controller: contact, decoration: const InputDecoration(labelText: 'راه ارتباطی (اختیاری)')),
              ],
            ),
          ),
        ),
        Card(
          color: _panel,
          margin: const EdgeInsets.all(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('بسته‌های فعال سرور', style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
                if (packages.isEmpty)
                  const Text('بسته فعالی موجود نیست.')
                else
                  ...packages.map(
                    (entry) => RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      value: entry['id'].toString(),
                      groupValue: selected,
                      onChanged: sending ? null : (value) => setState(() => selected = value),
                      title: Text((entry['title'] ?? 'بسته تبلیغاتی').toString()),
                      subtitle: Text(
                        '${entry['duration_hours'] ?? '?'} ساعت • ${money(entry['price_irr'])}',
                      ),
                      activeColor: accent,
                    ),
                  ),
                const Text(
                  'مدت و قیمت از سرور خوانده می‌شود و در این صفحه قابل تغییر نیست.',
                  style: TextStyle(color: Colors.white54, fontSize: 11),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: sending || loading || packages.isEmpty ? null : submit,
                    icon: sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                    label: Text(sending ? 'در حال ثبت…' : 'ارسال برای بررسی مدیر'),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
          child: Text('آگهی‌های من', style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
        ),
        if (ads.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text('هنوز آگهی‌ای ثبت نکرده‌ای.'),
            ),
          )
        else
          ...ads.map((ad) {
            final matching = campaigns
                .where((entry) => entry['advertisement_id'] == ad['id'])
                .toList();
            final campaign = matching.isEmpty ? null : matching.first;
            final adStatus = ad['status']?.toString() ?? 'نامشخص';
            final campaignStatus = campaign?['status']?.toString();
            final canPay = adStatus == 'approved' &&
                campaign != null &&
                (campaignStatus == 'draft' || campaignStatus == 'awaiting_payment');

            return Card(
              color: _panel,
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (adImageUrls[ad['id'].toString()] != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          adImageUrls[ad['id'].toString()]!,
                          height: 150,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text((ad['title'] ?? 'آگهی').toString()),
                      subtitle: Text(
                        'وضعیت بررسی: $adStatus' +
                            (ad['moderation_note'] == null
                                ? ''
                                : '\n${ad['moderation_note']}'),
                      ),
                      leading: Icon(Icons.campaign, color: accent),
                    ),
                    if (adStatus == 'draft' &&
                        (campaign == null || campaignStatus == 'draft'))
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: sending ||
                                  (campaign == null && selected == null)
                              ? null
                              : () => resumeDraftSubmission(ad),
                          icon: const Icon(Icons.restart_alt),
                          label: const Text('تکمیل ثبت آگهی و ارسال برای بررسی'),
                        ),
                      ),
                    if (canPay)
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: sending ? null : () => payCampaign(campaign),
                          icon: const Icon(Icons.payment),
                          label: Text(
                            campaignStatus == 'awaiting_payment'
                                ? 'ادامه پرداخت تبلیغ'
                                : 'پرداخت و فعال‌سازی تبلیغ',
                          ),
                        ),
                      ),
                    if (adStatus == 'pending_review')
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                          'پس از تأیید مدیر، امکان پرداخت و فعال‌سازی کمپین نمایش داده می‌شود.',
                          style: TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                      ),
                    if (campaign != null && !canPay)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'وضعیت کمپین: ${campaignStatus ?? 'نامشخص'}',
                          style: const TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                      ),
                    if (adStatus == 'approved' && campaign == null)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                          'آگهی تأیید شده اما کمپین پرداختی برای آن پیدا نشد؛ برای بررسی با پشتیبانی تماس بگیر.',
                          style: TextStyle(color: Colors.orangeAccent, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: load,
            icon: const Icon(Icons.refresh),
            label: const Text('به‌روزرسانی'),
          ),
        ),
      ],
    );
  }
}
