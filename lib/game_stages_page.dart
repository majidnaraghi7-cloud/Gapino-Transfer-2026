import 'package:flutter/material.dart';
import 'api_service.dart';
import 'wallet_state.dart';
import 'gold_hub.dart';

const _stageGold = Color(0xFFFFC857);
const _stageBg = Color(0xFF100D1B);
const _stagePanel = Color(0xFF211A32);

class GameStagesPage extends StatefulWidget {
  const GameStagesPage({super.key, required this.gameCode, required this.gameTitle});
  final String gameCode;
  final String gameTitle;

  @override
  State<GameStagesPage> createState() => _GameStagesPageState();
}

class _GameStagesPageState extends State<GameStagesPage> {
  bool _loading = true;
  bool _busy = false;
  String? _error;
  List<Map<String, dynamic>> _stages = [];
  Set<int> _unlocked = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final result = await ApiService.instance.gameStages();
      final catalog = Map<String, dynamic>.from(result['catalog'] as Map);
      final unlocked = Map<String, dynamic>.from(result['unlocked'] as Map? ?? {});
      final rows = (catalog[widget.gameCode] as List? ?? [])
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      final unlockedRows = (unlocked[widget.gameCode] as List? ?? [])
          .map((item) => int.tryParse(item.toString()) ?? 0)
          .toSet();
      if (!mounted) return;
      setState(() {
        _stages = rows;
        _unlocked = unlockedRows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _openStage(Map<String, dynamic> stageInfo) async {
    if (_busy) return;
    final stage = int.tryParse(stageInfo['stage']?.toString() ?? '') ?? 0;
    final cost = int.tryParse(stageInfo['cost']?.toString() ?? '') ?? 0;
    if (stage < 1) return;
    if (_unlocked.contains(stage)) {
      Navigator.pop(context, stage);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _stagePanel,
        title: const Text('بازکردن مرحله', style: TextStyle(color: _stageGold)),
        content: Text('برای بازکردن «${stageInfo['title']}»، ${cost.toString()} سکه از کیف پول مصرف می‌شود.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('تأیید و بازکردن')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ApiService.instance.unlockGameStage(widget.gameCode, stage);
      await WalletState.refresh();
      await _load();
      if (!mounted) return;
      Navigator.pop(context, stage);
    } catch (e) {
      if (!mounted) return;
      final message = e.toString().replaceFirst('Exception: ', '');
      final insufficientCoins =
          message.contains('موجودی سکه') || message.contains('کافی نیست');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red.shade800,
          action: insufficientCoins
              ? SnackBarAction(
                  label: 'رفتن به گلد',
                  textColor: _stageGold,
                  onPressed: () async {
                    await Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => const GoldHubPage(initialTab: 1),
                      ),
                    );
                    if (mounted) await _load();
                  },
                )
              : null,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _stageBg,
    appBar: AppBar(
      backgroundColor: _stageBg,
      title: Text('مراحل ${widget.gameTitle}', style: const TextStyle(color: _stageGold)),
      actions: [IconButton(onPressed: _loading || _busy ? null : _load, icon: const Icon(Icons.refresh_rounded, color: _stageGold))],
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator(color: _stageGold))
        : _error != null
            ? Center(child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.cloud_off_rounded, color: _stageGold, size: 44),
                  const SizedBox(height: 12),
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _load, child: const Text('تلاش دوباره')),
                ]),
              ))
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'بازشدن مراحل با کیف پول مشترک گپینو انجام می‌شود. هزینه و وضعیت بازشدن از سرور دریافت می‌شود.',
                    style: TextStyle(color: Colors.white70, height: 1.7),
                  ),
                  const SizedBox(height: 12),
                  for (final item in _stages)
                    Card(
                      color: _stagePanel,
                      child: ListTile(
                        leading: Icon(
                          _unlocked.contains(int.tryParse(item['stage'].toString()) ?? 0)
                              ? Icons.lock_open_rounded
                              : Icons.lock_rounded,
                          color: _stageGold,
                        ),
                        title: Text((item['title'] ?? 'مرحله').toString()),
                        subtitle: Text(
                          _unlocked.contains(int.tryParse(item['stage'].toString()) ?? 0)
                              ? 'باز است'
                              : '${item['cost']} سکه',
                          style: const TextStyle(color: Colors.white60),
                        ),
                        trailing: _busy
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: _stageGold))
                            : IconButton(
                                onPressed: () => _openStage(item),
                                icon: Icon(
                                  _unlocked.contains(int.tryParse(item['stage'].toString()) ?? 0)
                                      ? Icons.play_arrow_rounded
                                      : Icons.lock_open_rounded,
                                  color: _stageGold,
                                ),
                              ),
                      ),
                    ),
                ],
              ),
  );
}
