import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

const _gold = Color(0xFFFFC857);
const _purple = Color(0xFF8B45FF);
const _background = Color(0xFF100D1B);
const _panel = Color(0xFF211A32);

class ReflexArenaPage extends StatefulWidget {
  const ReflexArenaPage({super.key, required this.onScore});
  final void Function(int points) onScore;
  @override
  State<ReflexArenaPage> createState() => _ReflexArenaPageState();
}

class _ReflexArenaPageState extends State<ReflexArenaPage> {
  final _random = Random();
  Timer? _timer;
  int _seconds = 30, _score = 0, _target = 0;
  bool _running = false, _finished = false;

  void _start() {
    _timer?.cancel();
    setState(() {
      _seconds = 30; _score = 0; _target = _random.nextInt(9);
      _running = true; _finished = false;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_seconds <= 1) {
        timer.cancel();
        setState(() { _seconds = 0; _running = false; _finished = true; });
        widget.onScore(_score);
      } else {
        setState(() => _seconds--);
      }
    });
  }

  void _tap(int index) {
    if (!_running) return;
    setState(() {
      if (index == _target) {
        _score += 10;
        _target = _random.nextInt(9);
      } else {
        _score = max(0, _score - 2);
      }
    });
  }

  @override
  void dispose() { _timer?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) => _GameShell(
    title: 'REFLEX ARENA',
    subtitle: 'در ۳۰ ثانیه خانه هدف را پیدا کن؛ اشتباه‌ها امتیازت را کم می‌کنند.',
    child: Column(children: [
      Row(children: [
        Expanded(child: _StatTile(label: 'زمان', value: '$_seconds')),
        const SizedBox(width: 10),
        Expanded(child: _StatTile(label: 'امتیاز', value: '$_score')),
      ]),
      const SizedBox(height: 18),
      AspectRatio(
        aspectRatio: 1,
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 9,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3, crossAxisSpacing: 9, mainAxisSpacing: 9,
          ),
          itemBuilder: (context, index) {
            final active = _running && index == _target;
            return Material(
              color: active ? _gold : _panel,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _tap(index),
                child: Center(child: Icon(
                  active ? Icons.flash_on_rounded : Icons.circle_outlined,
                  color: active ? _background : Colors.white24,
                  size: active ? 42 : 30,
                )),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 18),
      if (_finished) Text('پایان بازی! امتیاز نهایی: $_score',
        style: const TextStyle(color: _gold, fontWeight: FontWeight.bold)),
      const SizedBox(height: 10),
      FilledButton.icon(
        onPressed: _running ? null : _start,
        icon: const Icon(Icons.play_arrow),
        label: Text(_finished ? 'دوباره بازی کن' : 'شروع چالش'),
      ),
    ]),
  );
}

class TicTacToePage extends StatefulWidget {
  const TicTacToePage({super.key, required this.onScore});
  final void Function(int points) onScore;
  @override
  State<TicTacToePage> createState() => _TicTacToePageState();
}

class _TicTacToePageState extends State<TicTacToePage> {
  List<String> _cells = List.filled(9, '');
  bool _playerTurn = true, _finished = false;
  String _message = 'تو با X بازی می‌کنی؛ نوبت توست.';
  static const _wins = <List<int>>[
    [0,1,2], [3,4,5], [6,7,8], [0,3,6],
    [1,4,7], [2,5,8], [0,4,8], [2,4,6],
  ];

  String? _winner(List<String> cells) {
    for (final line in _wins) {
      final mark = cells[line[0]];
      if (mark.isNotEmpty && mark == cells[line[1]] && mark == cells[line[2]]) return mark;
    }
    return null;
  }

  int? _computerMove() {
    for (final mark in ['O', 'X']) {
      for (var i = 0; i < 9; i++) {
        if (_cells[i].isNotEmpty) continue;
        final trial = List<String>.from(_cells)..[i] = mark;
        if (_winner(trial) == mark) return i;
      }
    }
    if (_cells[4].isEmpty) return 4;
    for (final i in [0,2,6,8]) { if (_cells[i].isEmpty) return i; }
    for (final i in [1,3,5,7]) { if (_cells[i].isEmpty) return i; }
    return null;
  }

  void _finish(String? winner) {
    _finished = true;
    if (winner == 'X') {
      _message = 'بردی! حرکت‌های خوبی داشتی.';
      widget.onScore(30);
    } else if (winner == 'O') {
      _message = 'این دور را رایانه برد؛ دوباره تلاش کن.';
    } else {
      _message = 'بازی مساوی شد.';
      widget.onScore(5);
    }
  }

  void _play(int index) {
    if (_finished || !_playerTurn || _cells[index].isNotEmpty) return;
    setState(() {
      _cells[index] = 'X';
      if (_winner(_cells) != null || !_cells.contains('')) {
        _finish(_winner(_cells)); return;
      }
      _playerTurn = false;
    });
    if (_finished) return;
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (!mounted || _finished) return;
      setState(() {
        final move = _computerMove();
        if (move != null) _cells[move] = 'O';
        if (_winner(_cells) != null || !_cells.contains('')) {
          _finish(_winner(_cells));
        } else {
          _playerTurn = true; _message = 'نوبت توست.';
        }
      });
    });
  }

  void _reset() {
    setState(() {
      _cells = List.filled(9, '');
      _playerTurn = true; _finished = false;
      _message = 'تو با X بازی می‌کنی؛ نوبت توست.';
    });
  }

  @override
  Widget build(BuildContext context) => _GameShell(
    title: 'TIC TAC TOE',
    subtitle: 'در برابر رایانه بازی کن؛ سه علامت را در یک ردیف قرار بده.',
    child: Column(children: [
      Text(_message, textAlign: TextAlign.center,
        style: const TextStyle(color: _gold, fontWeight: FontWeight.w600)),
      const SizedBox(height: 16),
      AspectRatio(
        aspectRatio: 1,
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 9,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3, crossAxisSpacing: 9, mainAxisSpacing: 9,
          ),
          itemBuilder: (context, index) => Material(
            color: _panel, borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _play(index),
              child: Center(child: Text(_cells[index], style: TextStyle(
                fontSize: 48, fontWeight: FontWeight.bold,
                color: _cells[index] == 'X' ? _gold : Colors.white,
              ))),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      OutlinedButton.icon(onPressed: _reset,
        icon: const Icon(Icons.refresh), label: const Text('بازی جدید')),
    ]),
  );
}

class RockPaperScissorsPage extends StatefulWidget {
  const RockPaperScissorsPage({super.key, required this.onScore});
  final void Function(int points) onScore;
  @override
  State<RockPaperScissorsPage> createState() => _RockPaperScissorsPageState();
}

class _RockPaperScissorsPageState extends State<RockPaperScissorsPage> {
  final _random = Random();
  static const _choices = ['سنگ', 'کاغذ', 'قیچی'];
  static const _icons = [Icons.circle, Icons.description, Icons.content_cut];
  int _player = 0, _computer = 0, _round = 0;
  int? _lastPlayer, _lastComputer;
  bool _finished = false;
  String _message = 'اولین حرکت را انتخاب کن؛ مسابقه تا سه برد ادامه دارد.';

  void _choose(int choice) {
    if (_finished) return;
    final computer = _random.nextInt(3);
    setState(() {
      _round++; _lastPlayer = choice; _lastComputer = computer;
      if (choice != computer) {
        if ((choice - computer + 3) % 3 == 1) {
          _player++; _message = 'این دور را بردی!';
        } else {
          _computer++; _message = 'این دور را رایانه برد.';
        }
      } else {
        _message = 'این دور مساوی شد.';
      }
      if (_player == 3 || _computer == 3 || _round >= 7) {
        _finished = true;
        if (_player > _computer) {
          _message = 'قهرمان مسابقه شدی! ' + _player.toString() + ' - ' + _computer.toString();
          widget.onScore(40);
        } else if (_player == _computer) {
          _message = 'مسابقه مساوی شد.';
          widget.onScore(10);
        } else {
          _message = 'رایانه برنده شد؛ یک مسابقه دیگر؟';
        }
      }
    });
  }

  void _reset() {
    setState(() {
      _player = 0; _computer = 0; _round = 0;
      _lastPlayer = null; _lastComputer = null; _finished = false;
      _message = 'اولین حرکت را انتخاب کن؛ مسابقه تا سه برد ادامه دارد.';
    });
  }

  @override
  Widget build(BuildContext context) => _GameShell(
    title: 'ROCK • PAPER • SCISSORS',
    subtitle: 'مسابقه حذفی؛ برای پیروزی باید سه دور را ببری.',
    child: Column(children: [
      Row(children: [
        Expanded(child: _StatTile(label: 'تو', value: '$_player')),
        const SizedBox(width: 10),
        Expanded(child: _StatTile(label: 'رایانه', value: '$_computer')),
      ]),
      const SizedBox(height: 18),
      Text(_message, textAlign: TextAlign.center,
        style: const TextStyle(color: _gold, fontWeight: FontWeight.w600)),
      if (_lastPlayer != null && _lastComputer != null) ...[
        const SizedBox(height: 14),
        Text('تو: ' + _choices[_lastPlayer!] + '     رایانه: ' + _choices[_lastComputer!],
          style: const TextStyle(fontSize: 17)),
      ],
      const SizedBox(height: 22),
      Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 12,
        children: List.generate(3, (index) => SizedBox(
          width: 92,
          child: FilledButton.tonal(
            onPressed: _finished ? null : () => _choose(index),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(_icons[index], size: 25), const SizedBox(height: 5),
              Text(_choices[index]),
            ]),
          ),
        )),
      ),
      const SizedBox(height: 18),
      OutlinedButton.icon(onPressed: _reset,
        icon: const Icon(Icons.refresh), label: const Text('مسابقه جدید')),
    ]),
  );
}

class _GameShell extends StatelessWidget {
  const _GameShell({required this.title, required this.subtitle, required this.child});
  final String title, subtitle;
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _background,
    appBar: AppBar(title: Text(title,
      style: const TextStyle(fontWeight: FontWeight.bold)),
      centerTitle: true, backgroundColor: _background),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(18), children: [
      Text(subtitle, textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white70, height: 1.6)),
      const SizedBox(height: 20), child,
    ])),
  );
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
    decoration: BoxDecoration(
      color: _panel, borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _purple.withValues(alpha: 0.5)),
    ),
    child: Column(children: [
      Text(value, style: const TextStyle(
        color: _gold, fontSize: 24, fontWeight: FontWeight.bold)),
      const SizedBox(height: 4),
      Text(label, style: const TextStyle(color: Colors.white60)),
    ]),
  );
}
