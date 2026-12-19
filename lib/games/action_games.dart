import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

const _gold = Color(0xFFFFC857);
const _purple = Color(0xFF8B45FF);
const _bg = Color(0xFF100D1B);
const _panel = Color(0xFF211A32);

class EndlessChasePage extends StatefulWidget {
  const EndlessChasePage({super.key, required this.onScore});
  final void Function(int) onScore;
  @override
  State<EndlessChasePage> createState() => _EndlessChasePageState();
}

class _EndlessChasePageState extends State<EndlessChasePage> {
  final _random = Random();
  final List<_ChaseObstacle> _obstacles = [];
  Timer? _timer;
  int _lane = 1, _ticks = 0, _score = 0;
  bool _running = false, _finished = false;

  void _start() {
    _timer?.cancel();
    setState(() {
      _lane = 1; _ticks = 0; _score = 0;
      _obstacles.clear(); _running = true; _finished = false;
    });
    _timer = Timer.periodic(const Duration(milliseconds: 420), (_) {
      if (!mounted || !_running) return;
      setState(() {
        _ticks++;
        for (var i = 0; i < _obstacles.length; i++) {
          _obstacles[i] += 1;
        }
        _obstacles.removeWhere((row) => row > 6);
        if (_ticks % 2 == 0 && _random.nextInt(100) < 82) {
          _obstacles.add(_random.nextInt(3));
        }
        _score++;
        if (_obstacles.contains(6)) _finish();
      });
    });
  }

  void _finish() {
    _running = false; _finished = true;
    _timer?.cancel();
    widget.onScore(_score);
  }

  void _move(int direction) {
    if (!_running) return;
    setState(() => _lane = (_lane + direction).clamp(0, 2));
  }

  @override
  void dispose() { _timer?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) => _ActionShell(
    title: 'تعقیب بی‌پایان',
    subtitle: 'از تعقیب‌کننده فرار کن، مسیر را عوض کن و تا جای ممکن زنده بمان.',
    child: Column(children: [
      _ScoreStrip(label: 'مسافت', value: '$_score'),
      const SizedBox(height: 14),
      AspectRatio(aspectRatio: 0.78, child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 21,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 8),
        itemBuilder: (context, i) {
          final row = i ~/ 3, lane = i % 3;
          final player = row == 6 && lane == _lane;
          final obstacle = _obstacles.any((item) => item.row == row && item.lane == lane);
          return Container(
            decoration: BoxDecoration(color: player ? _gold : _panel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _purple.withValues(alpha: .45))),
            child: Center(child: Icon(
              player ? Icons.directions_run : obstacle ? Icons.warning_amber_rounded : Icons.circle,
              color: player ? _bg : (obstacle ? Colors.redAccent : Colors.white12),
              size: player || obstacle ? 30 : 12)),
          );
        })),
      if (_finished) const Text('تعقیب‌کننده به تو رسید! دوباره تلاش کن.',
        style: TextStyle(color: _gold)),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton.filledTonal(onPressed: _running ? () => _move(-1) : null,
          icon: const Icon(Icons.arrow_back)),
        const SizedBox(width: 24),
        IconButton.filledTonal(onPressed: _running ? () => _move(1) : null,
          icon: const Icon(Icons.arrow_forward)),
      ]),
      const SizedBox(height: 10),
      FilledButton.icon(onPressed: _running ? null : _start,
        icon: const Icon(Icons.play_arrow),
        label: Text(_finished ? 'فرار دوباره' : 'شروع تعقیب')),
    ]),
  );
}

class _ChaseObstacle {
  _ChaseObstacle(this.lane, this.row);
  final int lane;
  int row;
}

class FreeFallActionPage extends StatefulWidget {
  const FreeFallActionPage({super.key, required this.onScore});
  final void Function(int) onScore;
  @override
  State<FreeFallActionPage> createState() => _FreeFallActionPageState();
}

class _FreeFallActionPageState extends State<FreeFallActionPage> {
  final _random = Random();
  final List<_FallingHazard> _hazards = [];
  Timer? _timer;
  int _lane = 1, _ticks = 0, _score = 0;
  bool _running = false, _finished = false;

  void _start() {
    _timer?.cancel();
    setState(() {
      _lane = 1; _ticks = 0; _score = 0;
      _hazards.clear(); _running = true; _finished = false;
    });
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || !_running) return;
      setState(() {
        _ticks++;
        for (final hazard in _hazards) { hazard.progress += .025; }
        _hazards.removeWhere((h) => h.progress > 1.1);
        if (_ticks % 12 == 0) _hazards.add(_FallingHazard(_random.nextInt(3), 0));
        _score++;
        if (_hazards.any((h) => h.lane == _lane && h.progress > .84 && h.progress < 1.04)) {
          _finish();
        }
      });
    });
  }

  void _finish() {
    _running = false; _finished = true;
    _timer?.cancel();
    widget.onScore(_score ~/ 10);
  }

  void _move(int direction) {
    if (!_running) return;
    setState(() => _lane = (_lane + direction).clamp(0, 2));
  }

  @override
  void dispose() { _timer?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) => _ActionShell(
    title: 'سقوط آزاد',
    subtitle: 'در حال سقوط از برج در حال تخریب، مسیرت را در هوا تغییر بده و از موانع دوری کن.',
    child: Column(children: [
      _ScoreStrip(label: 'زمان بقا', value: '${_score ~/ 10}'),
      const SizedBox(height: 12),
      SizedBox(height: 330, child: Stack(children: [
        Row(children: List.generate(3, (lane) => Expanded(child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(color: _panel,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _purple.withValues(alpha: .4))),
        )))),
        ..._hazards.map((h) => Positioned(
          top: h.progress * 290,
          left: (MediaQuery.of(context).size.width - 72) / 3 * h.lane + 8,
          child: const Icon(Icons.broken_image, color: Colors.deepOrangeAccent, size: 32))),
        Positioned(bottom: 8, left: 0, right: 0,
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(3, (i) => Icon(
              i == _lane ? Icons.paragliding : Icons.circle,
              size: i == _lane ? 42 : 10,
              color: i == _lane ? (_running ? _gold : Colors.white38) : Colors.white10,
            )))),
      ])),
      if (_finished) const Text('با مانع برخورد کردی؛ یک سقوط تازه را امتحان کن.',
        style: TextStyle(color: _gold)),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton.filledTonal(onPressed: _running ? () => _move(-1) : null,
          icon: const Icon(Icons.arrow_back)),
        const SizedBox(width: 24),
        IconButton.filledTonal(onPressed: _running ? () => _move(1) : null,
          icon: const Icon(Icons.arrow_forward)),
      ]),
      const SizedBox(height: 10),
      FilledButton.icon(onPressed: _running ? null : _start,
        icon: const Icon(Icons.play_arrow), label: Text(_finished ? 'سقوط دوباره' : 'شروع سقوط')),
    ]),
  );
}

class _FallingHazard {
  _FallingHazard(this.lane, this.progress);
  final int lane;
  double progress;
}

class PenaltyFreeKickPage extends StatefulWidget {
  const PenaltyFreeKickPage({super.key, required this.onScore});
  final void Function(int) onScore;
  @override
  State<PenaltyFreeKickPage> createState() => _PenaltyFreeKickPageState();
}

class _PenaltyFreeKickPageState extends State<PenaltyFreeKickPage> {
  final _random = Random();
  String _mode = 'پنالتی';
  int _round = 0, _goals = 0, _aim = 1;
  double _power = .65;
  bool _resultVisible = false, _finished = false;
  String _message = 'گوشه دروازه و قدرت ضربه را انتخاب کن.';

  void _shoot() {
    if (_finished) return;
    final keeper = _random.nextInt(3);
    final accuracy = _power >= .45 && _power <= .82;
    final scored = keeper != _aim && accuracy;
    setState(() {
      _round++;
      if (scored) _goals++;
      _message = scored ? 'گل شد! دروازه‌بان جا ماند.' :
        keeper == _aim ? 'دروازه‌بان مسیر توپ را خواند.' : 'ضربه از دقت کافی برخوردار نبود.';
      _resultVisible = true;
      if (_round >= 5) {
        _finished = true;
        widget.onScore(_goals * 20);
      }
    });
  }

  void _next() {
    setState(() {
      _aim = 1; _power = .65; _resultVisible = false;
      _message = 'هدف بعدی را انتخاب کن.';
    });
  }

  void _reset() {
    setState(() {
      _round = 0; _goals = 0; _aim = 1; _power = .65;
      _resultVisible = false; _finished = false;
      _message = 'گوشه دروازه و قدرت ضربه را انتخاب کن.';
    });
  }

  @override
  Widget build(BuildContext context) => _ActionShell(
    title: 'پنالتی و ضربه آزاد',
    subtitle: 'در هر مسابقه پنج ضربه داری؛ هدف و قدرت را دقیق انتخاب کن.',
    child: Column(children: [
      Row(children: [
        Expanded(child: ChoiceChip(label: const Text('پنالتی'),
          selected: _mode == 'پنالتی', onSelected: (_) => setState(() => _mode = 'پنالتی'))),
        const SizedBox(width: 8),
        Expanded(child: ChoiceChip(label: const Text('ضربه آزاد'),
          selected: _mode == 'ضربه آزاد', onSelected: (_) => setState(() => _mode = 'ضربه آزاد'))),
      ]),
      _ScoreStrip(label: 'گل‌ها / ضربه‌ها', value: '$_goals / $_round'),
      const SizedBox(height: 16),
      Container(height: 150, padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFF174A35),
          borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white24)),
        child: Column(children: [
          const Text('دروازه', style: TextStyle(color: Colors.white)),
          const Spacer(),
          Row(children: List.generate(3, (i) => Expanded(child: InkWell(
            onTap: _resultVisible || _finished ? null : () => setState(() => _aim = i),
            child: Container(height: 75, margin: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: _aim == i ? _gold.withValues(alpha: .3) : Colors.white10,
                border: Border.all(color: _aim == i ? _gold : Colors.white30)),
              child: Center(child: Icon(i == 1 ? Icons.sports_soccer : Icons.circle_outlined,
                color: _aim == i ? _gold : Colors.white54, size: 28)),
            ),
          )))),
        ])),
      const SizedBox(height: 14),
      Text('قدرت ضربه: ${(_power * 100).round()}%'),
      Slider(value: _power, onChanged: _resultVisible || _finished ? null : (v) => setState(() => _power = v)),
      Text(_message, textAlign: TextAlign.center, style: const TextStyle(color: _gold)),
      const SizedBox(height: 12),
      if (!_resultVisible && !_finished)
        FilledButton.icon(onPressed: _shoot, icon: const Icon(Icons.sports_soccer),
          label: Text(_mode == 'پنالتی' ? 'شوت پنالتی' : 'اجرای ضربه آزاد')),
      if (_resultVisible && !_finished)
        OutlinedButton(onPressed: _next, child: const Text('ضربه بعدی')),
      if (_finished) ...[
        Text('نتیجه نهایی: $_goals گل از ۵ ضربه',
          style: const TextStyle(fontWeight: FontWeight.bold)),
        FilledButton(onPressed: _reset, child: const Text('مسابقه جدید')),
      ],
    ]),
  );
}

class _ActionShell extends StatelessWidget {
  const _ActionShell({required this.title, required this.subtitle, required this.child});
  final String title, subtitle;
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    appBar: AppBar(title: Text(title), backgroundColor: _bg, centerTitle: true),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
      Text(subtitle, textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white70, height: 1.7)),
      const SizedBox(height: 18), child,
    ])),
  );
}

class _ScoreStrip extends StatelessWidget {
  const _ScoreStrip({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _purple.withValues(alpha: .45))),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white70)),
      Text(value, style: const TextStyle(color: _gold, fontSize: 22, fontWeight: FontWeight.bold)),
    ]),
  );
}
