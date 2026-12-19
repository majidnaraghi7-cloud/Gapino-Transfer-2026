import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

const _gold = Color(0xFFFFC857);
const _purple = Color(0xFF8B45FF);
const _bg = Color(0xFF100D1B);
const _panel = Color(0xFF211A32);

class EndlessChasePage extends StatefulWidget {
  const EndlessChasePage({super.key, required this.onScore, this.stage = 1});
  final void Function(int) onScore;
  final int stage;
  @override
  State<EndlessChasePage> createState() => _EndlessChasePageState();
}

class _EndlessChasePageState extends State<EndlessChasePage> {
  final _random = Random();
  final List<_ChaseObstacle> _obstacles = [];
  Timer? _timer;
  int _lane = 1, _ticks = 0, _score = 0, _computerScore = 0;
  bool _running = false, _finished = false;

  void _start() {
    _timer?.cancel();
    setState(() {
      _lane = 1; _ticks = 0; _score = 0; _computerScore = 0;
      _obstacles.clear(); _running = true; _finished = false;
    });
    _timer = Timer.periodic(Duration(milliseconds: max(220, 500 - widget.stage * 45)), (_) {
      if (!mounted || !_running) return;
      setState(() {
        _ticks++;
        for (final obstacle in _obstacles) { obstacle.row += 1; }
        _obstacles.removeWhere((obstacle) => obstacle.row > 6);
        if (_ticks % 2 == 0 && _random.nextInt(100) < min(96, 72 + widget.stage * 6)) {
          _obstacles.add(_ChaseObstacle(_random.nextInt(3), 0));
        }
        _score++;
        if (_random.nextInt(100) < min(95, 65 + widget.stage * 7)) _computerScore++;
        if (_obstacles.any((obstacle) => obstacle.row == 6 && obstacle.lane == _lane)) _finish();
      });
    });
  }

  void _finish() {
    _running = false; _finished = true;
    _timer?.cancel();
    if (_score > _computerScore) widget.onScore(_score + 20);
  }

  void _move(int direction) {
    if (!_running) return;
    setState(() => _lane = (_lane + direction).clamp(0, 2).toInt().toInt());
  }

  @override
  void dispose() { _timer?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) => _ActionShell(
    title: 'تعقیب بی‌پایان',
    subtitle: 'از تعقیب‌کننده فرار کن، مسیر را عوض کن و تا جای ممکن زنده بمان.',
    child: Column(children: [
      _ScoreStrip(label: 'مسافت تو / رایانه', value: '$_score / $_computerScore'),
      const Text('حریف رایانه‌ای: تعقیب‌کننده و رکوردساز هوشمند', style: TextStyle(color: _gold)),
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
      if (_finished) Text(_score > _computerScore ? 'از رقیب رایانه‌ای جلو افتادی!' : 'رقیب رایانه‌ای رکورد بهتری ثبت کرد؛ دوباره تلاش کن.',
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
  const FreeFallActionPage({super.key, required this.onScore, this.stage = 1});
  final void Function(int) onScore;
  final int stage;
  @override
  State<FreeFallActionPage> createState() => _FreeFallActionPageState();
}

class _FreeFallActionPageState extends State<FreeFallActionPage> {
  final _random = Random();
  final List<_FallingHazard> _hazards = [];
  Timer? _timer;
  int _lane = 1, _ticks = 0, _score = 0, _computerScore = 0;
  bool _running = false, _finished = false;

  void _start() {
    _timer?.cancel();
    setState(() {
      _lane = 1; _ticks = 0; _score = 0; _computerScore = 0;
      _hazards.clear(); _running = true; _finished = false;
    });
    _timer = Timer.periodic(Duration(milliseconds: max(55, 125 - widget.stage * 15)), (_) {
      if (!mounted || !_running) return;
      setState(() {
        _ticks++;
        for (final hazard in _hazards) { hazard.progress += .02 + widget.stage * .004; }
        _hazards.removeWhere((h) => h.progress > 1.1);
        if (_ticks % max(6, 14 - widget.stage * 2) == 0) _hazards.add(_FallingHazard(_random.nextInt(3), 0));
        _score++;
        if (_random.nextInt(100) < min(96, 70 + widget.stage * 5)) _computerScore++;
        if (_hazards.any((h) => h.lane == _lane && h.progress > .84 && h.progress < 1.04)) {
          _finish();
        }
      });
    });
  }

  void _finish() {
    _running = false; _finished = true;
    _timer?.cancel();
    if (_score > _computerScore) widget.onScore(_score ~/ 10 + 20);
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
      _ScoreStrip(label: 'زمان تو / رایانه', value: '${_score ~/ 10} / ${_computerScore ~/ 10}'),
      const Text('حریف رایانه‌ای: سقوط‌گر هوشمند رقیب', style: TextStyle(color: _gold)),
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
      if (_finished) Text(_score > _computerScore ? 'از سقوط‌گر رایانه‌ای بیشتر دوام آوردی!' : 'رقیب رایانه‌ای بیشتر دوام آورد؛ دوباره تلاش کن.',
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
  const PenaltyFreeKickPage({super.key, required this.onScore, this.stage = 1});
  final void Function(int) onScore;
  final int stage;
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
    final accuracy = _power >= (.45 - widget.stage * .02) && _power <= (.82 + widget.stage * .015);
    final keeperReadsShot = widget.stage >= 3 && _random.nextInt(100) < widget.stage * 10;
    final scored = keeper != _aim && accuracy && !keeperReadsShot;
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
      const Text('دروازه‌بان حریف با هوش مصنوعی تصمیم می‌گیرد', style: TextStyle(color: _gold)),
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


class DroneArenaPage extends StatefulWidget {
  const DroneArenaPage({super.key, required this.onScore, this.stage = 1});
  final void Function(int) onScore;
  final int stage;
  @override
  State<DroneArenaPage> createState() => _DroneArenaPageState();
}

class _DroneArenaPageState extends State<DroneArenaPage> {
  final _random = Random();
  Timer? _timer;
  int _playerLane = 1, _enemyLane = 1, _playerHits = 0, _enemyHits = 0, _seconds = 0;
  bool _running = false, _finished = false;
  String _result = 'پهپاد خودت را هدایت کن و با زمان‌بندی مناسب شلیک کن.';

  void _start() {
    _timer?.cancel();
    setState(() {
      _playerLane = 1; _enemyLane = 1; _playerHits = 0; _enemyHits = 0;
      _seconds = 0; _running = true; _finished = false;
      _result = 'نبرد آغاز شد!';
    });
    _timer = Timer.periodic(const Duration(milliseconds: 650), (_) {
      if (!mounted || !_running) return;
      setState(() {
        _seconds++;
        if (_random.nextInt(4) < min(4, 1 + widget.stage)) _enemyLane = _random.nextInt(3);
        if (_random.nextInt(100) < 42 && _playerLane == _enemyLane) _playerHits++;
        if (_random.nextInt(100) < min(75, 22 + widget.stage * 9) && _random.nextInt(3) == _playerLane) _enemyHits++;
        if (_playerHits >= 5 || _enemyHits >= 5 || _seconds >= 25) _finish();
      });
    });
  }

  void _finish() {
    _running = false; _finished = true; _timer?.cancel();
    final win = _playerHits > _enemyHits;
    _result = _playerHits == _enemyHits ? 'نبرد مساوی شد.' :
      win ? 'پیروز شدی! پهپاد رایانه را شکست دادی.' : 'حریف رایانه‌ای این نبرد را برد.';
    if (win) widget.onScore(60 + _playerHits * 5);
  }

  @override
  void dispose() { _timer?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) => _ActionShell(
    title: 'نبرد پهپادی',
    subtitle: 'با پهپاد هوشمند رایانه روبه‌رو شو؛ مسیر را عوض کن و در لحظه مناسب شلیک کن.',
    child: Column(children: [
      _ScoreStrip(label: 'اصابت تو / رایانه', value: '$_playerHits / $_enemyHits'),
      const SizedBox(height: 12),
      Container(height: 230, decoration: BoxDecoration(color: _panel,
        borderRadius: BorderRadius.circular(18)),
        child: Column(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: List.generate(3, (i) =>
            Icon(i == _enemyLane ? Icons.airplanemode_active : Icons.circle,
              size: i == _enemyLane ? 42 : 12, color: i == _enemyLane ? Colors.redAccent : Colors.white12))),
          const Icon(Icons.flash_on, color: _gold, size: 30),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: List.generate(3, (i) =>
            Icon(i == _playerLane ? Icons.flight : Icons.circle,
              size: i == _playerLane ? 42 : 12, color: i == _playerLane ? _gold : Colors.white12))),
        ])),
      const SizedBox(height: 10),
      Text(_result, textAlign: TextAlign.center, style: const TextStyle(color: _gold)),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton.filledTonal(onPressed: _running ? () => setState(() => _playerLane = (_playerLane - 1).clamp(0, 2).toInt()) : null, icon: const Icon(Icons.arrow_back)),
        IconButton.filledTonal(onPressed: _running ? () { if (_playerLane == _enemyLane) setState(() => _playerHits++); } : null, icon: const Icon(Icons.bolt)),
        IconButton.filledTonal(onPressed: _running ? () => setState(() => _playerLane = (_playerLane + 1).clamp(0, 2).toInt()) : null, icon: const Icon(Icons.arrow_forward)),
      ]),
      FilledButton(onPressed: _running ? null : _start, child: Text(_finished ? 'نبرد دوباره' : 'شروع نبرد')),
    ]),
  );
}

class MotorRacingPage extends StatefulWidget {
  const MotorRacingPage({super.key, required this.onScore, this.stage = 1});
  final void Function(int) onScore;
  final int stage;
  @override
  State<MotorRacingPage> createState() => _MotorRacingPageState();
}

class _MotorRacingPageState extends State<MotorRacingPage> {
  final _random = Random();
  Timer? _timer;
  int _lane = 1, _rivalLane = 0, _distance = 0, _rivalDistance = 0;
  int _ticks = 0;
  bool _running = false, _finished = false;
  String _result = 'از رقیب رایانه‌ای سبقت بگیر و مراقب موانع باش.';

  void _start() {
    _timer?.cancel();
    setState(() {
      _lane = 1; _rivalLane = 0; _distance = 0; _rivalDistance = 0;
      _ticks = 0; _running = true; _finished = false;
      _result = 'مسابقه شروع شد!';
    });
    _timer = Timer.periodic(const Duration(milliseconds: 450), (_) {
      if (!mounted || !_running) return;
      setState(() {
        _ticks++;
        _distance += 1 + (_lane == 1 ? 1 : 0);
        _rivalDistance += 1 + (_random.nextInt(100) < min(85, 15 + widget.stage * 15) ? 1 : 0);
        if (_random.nextInt(3) == 0) _rivalLane = _random.nextInt(3);
        if (_lane == _rivalLane && _random.nextInt(100) < 22) _distance = max(0, _distance - 2);
        if (_ticks >= 35) _finish();
      });
    });
  }

  void _finish() {
    _running = false; _finished = true; _timer?.cancel();
    final win = _distance >= _rivalDistance;
    _result = win ? 'از رقیب رایانه‌ای جلو زدی!' : 'رقیب رایانه‌ای زودتر به خط پایان رسید.';
    if (win) widget.onScore(50 + (_distance - _rivalDistance).clamp(0, 50).toInt());
  }

  @override
  void dispose() { _timer?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) => _ActionShell(
    title: 'موتورسوار تعقیبی',
    subtitle: 'در مسیر سه‌بانده با موتور مسابقه بده؛ از رقیب رایانه‌ای سبقت بگیر و از برخورد دوری کن.',
    child: Column(children: [
      _ScoreStrip(label: 'مسافت تو / رقیب', value: '$_distance / $_rivalDistance'),
      const SizedBox(height: 12),
      Container(height: 260, decoration: BoxDecoration(color: _panel,
        borderRadius: BorderRadius.circular(18)),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: List.generate(3, (i) =>
          Column(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            Icon(i == _rivalLane ? Icons.two_wheeler : Icons.circle,
              color: i == _rivalLane ? Colors.redAccent : Colors.white12, size: i == _rivalLane ? 38 : 10),
            Icon(i == _lane ? Icons.motorcycle : Icons.circle,
              color: i == _lane ? _gold : Colors.white12, size: i == _lane ? 42 : 10),
          ])))),
      const SizedBox(height: 10),
      Text(_result, textAlign: TextAlign.center, style: const TextStyle(color: _gold)),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton.filledTonal(onPressed: _running ? () => setState(() => _lane = (_lane - 1).clamp(0, 2).toInt()) : null, icon: const Icon(Icons.arrow_back)),
        const SizedBox(width: 20),
        IconButton.filledTonal(onPressed: _running ? () => setState(() => _lane = (_lane + 1).clamp(0, 2).toInt()) : null, icon: const Icon(Icons.arrow_forward)),
      ]),
      FilledButton(onPressed: _running ? null : _start, child: Text(_finished ? 'مسابقه دوباره' : 'شروع مسابقه')),
    ]),
  );
}
