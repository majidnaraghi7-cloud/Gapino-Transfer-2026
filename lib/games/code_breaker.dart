
import 'dart:math';
import 'package:flutter/material.dart';

class CodeBreakerPage extends StatefulWidget {
  const CodeBreakerPage({super.key});

  @override
  State<CodeBreakerPage> createState() => _CodeBreakerPageState();
}

class _CodeBreakerPageState extends State<CodeBreakerPage> {
  final Random _random = Random();
  final TextEditingController _controller = TextEditingController();

  late List<int> _secret;
  final List<Map<String, dynamic>> _history = [];

  int _attempts = 0;
  int _score = 0;
  bool _finished = false;
  bool _won = false;

  static const Color gold = Color(0xFFD8B66A);
  static const Color background = Color(0xFF101019);
  static const Color panel = Color(0xFF1D1D2B);

  @override
  void initState() {
    super.initState();
    _newGame();
  }

  void _newGame() {
    final digits = List<int>.generate(10, (i) => i)..shuffle(_random);
    _secret = digits.take(4).toList();
    _history.clear();
    _attempts = 0;
    _finished = false;
    _won = false;
    _controller.clear();
    setState(() {});
  }

  void _submitGuess() {
    if (_finished) return;

    final value = _controller.text.trim();

    if (value.length != 4 ||
        int.tryParse(value) == null ||
        value.split('').toSet().length != 4) {
      _showMessage('یک عدد چهاررقمی بدون رقم تکراری وارد کن.');
      return;
    }

    final guess = value.split('').map(int.parse).toList();

    int exact = 0;
    int misplaced = 0;

    for (int i = 0; i < 4; i++) {
      if (guess[i] == _secret[i]) {
        exact++;
      } else if (_secret.contains(guess[i])) {
        misplaced++;
      }
    }

    _attempts++;

    final success = exact == 4;

    _history.insert(0, {
      'guess': value,
      'exact': exact,
      'misplaced': misplaced,
    });

    if (success) {
      _won = true;
      _finished = true;
      _score = (1100 - (_attempts - 1) * 100).clamp(100, 1100);
    } else if (_attempts >= 10) {
      _finished = true;
    }

    _controller.clear();
    setState(() {});
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: panel,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        foregroundColor: Colors.white,
        title: const Text(
          'CODE BREAKER',
          style: TextStyle(
            letterSpacing: 2,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Icon(
              Icons.lock_open_rounded,
              color: gold,
              size: 62,
            ),
            const SizedBox(height: 12),
            const Text(
              'رمز چهاررقمی را کشف کن',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '۱۰ فرصت داری. هر رقم فقط یک بار استفاده شده است.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                _infoCard('فرصت باقی‌مانده', '${10 - _attempts}'),
                const SizedBox(width: 12),
                _infoCard('امتیاز این دور', '$_score'),
              ],
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: panel,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: gold.withValues(alpha: 0.35)),
              ),
              child: Column(
                children: [
                  TextField(
                    controller: _controller,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    textAlign: TextAlign.center,
                    enabled: !_finished,
                    style: const TextStyle(
                      color: gold,
                      fontSize: 30,
                      letterSpacing: 12,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: const InputDecoration(
                      counterText: '',
                      hintText: '••••',
                      hintStyle: TextStyle(color: Colors.white24),
                      border: InputBorder.none,
                    ),
                    onSubmitted: (_) => _submitGuess(),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _finished ? null : _submitGuess,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: gold,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      child: const Text(
                        'بررسی رمز',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (_finished)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: panel,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Icon(
                      _won ? Icons.emoji_events : Icons.lock,
                      color: gold,
                      size: 42,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _won ? 'آفرین! رمز را کشف کردی.' : 'فرصت‌ها تمام شد!',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'رمز صحیح: ${_secret.join()}',
                      style: const TextStyle(color: gold, fontSize: 20),
                    ),
                    if (_won)
                      Text(
                        'امتیاز کسب‌شده: $_score',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _newGame,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: gold,
                        foregroundColor: Colors.black,
                      ),
                      child: const Text('شروع بازی جدید'),
                    ),
                  ],
                ),
              ),
            const Text(
              'تاریخچه حدس‌ها',
              style: TextStyle(
                color: gold,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            if (_history.isEmpty)
              const Text(
                'هنوز حدسی ثبت نشده است.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white38),
              ),
            ..._history.map((item) => Container(
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: panel,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        item['guess'],
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          letterSpacing: 4,
                        ),
                      ),
                      Text(
                        'درست: ${item['exact']}  |  جابه‌جا: ${item['misplaced']}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _infoCard(String title, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(title, style: const TextStyle(color: Colors.white60)),
            const SizedBox(height: 7),
            Text(
              value,
              style: const TextStyle(
                color: gold,
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
