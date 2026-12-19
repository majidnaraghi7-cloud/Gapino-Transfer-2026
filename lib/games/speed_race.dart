import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

class SpeedRacePage extends StatefulWidget {
  final void Function(int) onScore;
  const SpeedRacePage({super.key, required this.onScore});

  @override
  State<SpeedRacePage> createState() => _SpeedRacePageState();
}

class _SpeedRacePageState extends State<SpeedRacePage> {
  final _random = Random();
  Timer? _timer;
  Timer? _clockTimer;
  int _lane = 1;
  int _obstacleLane = 0;
  int _score = 0;
  int _best = 0;
  int _seconds = 45;
  bool _running = false;
  bool _finished = false;

  void _start() {
    _timer?.cancel();
    _clockTimer?.cancel();
    setState(() {
      _lane = 1; _obstacleLane = _random.nextInt(2) == 0 ? 0 : 2;
      _score = 0; _seconds = 45; _running = true; _finished = false;
    });
    _timer = Timer.periodic(const Duration(milliseconds: 650), (timer) {
      if (!mounted || !_running) return;
      if (_obstacleLane == _lane) {
        _endRace();
        return;
      }
      setState(() {
        _score += 2;
        _obstacleLane = _random.nextInt(3);
      });
    });
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || !_running) return;
      if (_seconds <= 1) {
        setState(() => _seconds = 0);
        _endRace();
      } else {
        setState(() => _seconds--);
      }
    });
  }

  void _endRace() {
    _timer?.cancel();
    _clockTimer?.cancel();
    if (!_running) return;
    setState(() { _running = false; _finished = true; _best = max(_best, _score); });
    if (_score > 0) widget.onScore(_score);
  }

  void _move(int lane) {
    if (_running) setState(() => _lane = lane);
  }

  @override
  void dispose() { _timer?.cancel(); _clockTimer?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF100D1B),
    appBar: AppBar(title: const Text('مسابقه سرعت'), backgroundColor: const Color(0xFF211A32)),
    body: SafeArea(child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _stat('امتیاز', '$_score'), _stat('زمان', '$_seconds'), _stat('رکورد', '$_best'),
        ]),
        const SizedBox(height: 18),
        Expanded(child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF292936),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFFFC857), width: 2),
          ),
          child: Row(children: List.generate(3, (i) => Expanded(child: Container(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: i == 2 ? Colors.transparent : Colors.white24, width: 2)),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const SizedBox(height: 12),
              if (_running && _obstacleLane == i)
                const Icon(Icons.warning_rounded, color: Colors.orangeAccent, size: 42)
              else
                const SizedBox(height: 42),
              const Spacer(),
              if (_running && _lane == i)
                const Icon(Icons.directions_car_filled, color: Color(0xFFFFC857), size: 52)
              else
                const SizedBox(height: 52),
              const SizedBox(height: 14),
            ]),
          )))),
        )),
        const SizedBox(height: 16),
        const Text('برای تغییر مسیر، یکی از خطوط را انتخاب کن', style: TextStyle(color: Colors.white70)),
        const SizedBox(height: 10),
        Row(children: List.generate(3, (i) => Expanded(child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: ElevatedButton(
            onPressed: _running ? () => _move(i) : null,
            style: ElevatedButton.styleFrom(backgroundColor: _lane == i ? const Color(0xFFFFC857) : const Color(0xFF49345F), foregroundColor: Colors.black),
            child: Text('مسیر ${i + 1}'),
          ),
        )))),
        const SizedBox(height: 12),
        if (!_running) ...[
          if (_finished) Text('مسابقه تمام شد؛ امتیاز تو: $_score', style: const TextStyle(color: Color(0xFFFFC857), fontSize: 17)),
          SizedBox(width: double.infinity, child: ElevatedButton(
            onPressed: _start,
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFC857), foregroundColor: Colors.black, padding: const EdgeInsets.all(15)),
            child: Text(_finished ? 'مسابقه دوباره' : 'شروع مسابقه'),
          )),
        ],
      ]),
    )),
  );

  Widget _stat(String label, String value) => Column(children: [
    Text(label, style: const TextStyle(color: Colors.white60)),
    Text(value, style: const TextStyle(color: Color(0xFFFFC857), fontSize: 22, fontWeight: FontWeight.bold)),
  ]);
}
