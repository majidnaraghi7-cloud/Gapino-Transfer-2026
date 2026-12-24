import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart' hide Material;
import 'package:flutter_scene/scene.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'mystery_case_engine.dart';
import 'mystery_case_progress_store.dart';
import '../gold_hub.dart';
import '../game_branding.dart';
import '../api_service.dart';
import '../theme/gapino_visual_system.dart';

const _bg = Color(0xFF080A13);
const _gold = Color(0xFFFFD27A);

const _renderQualityKey = 'gapino.games.render_quality';

Future<int> _loadRenderQuality() async {
  final prefs = await SharedPreferences.getInstance();
  return (prefs.getInt(_renderQualityKey) ?? 3).clamp(0, 3).toInt();
}

Future<void> _saveRenderQuality(int value) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setInt(_renderQualityKey, value.clamp(0, 3).toInt());
}

String _faDigits(int value) => value.toString()
    .replaceAll('0', '۰').replaceAll('1', '۱').replaceAll('2', '۲')
    .replaceAll('3', '۳').replaceAll('4', '۴').replaceAll('5', '۵')
    .replaceAll('6', '۶').replaceAll('7', '۷').replaceAll('8', '۸')
    .replaceAll('9', '۹');

/// Competitive race rewards are granted only for a completed run.
int raceScoreReward({required bool completed, required int score}) =>
    completed ? score : 0;

/// Converts a horizontal swipe into a bounded lane change.
/// Short, fast flicks are accepted as well as longer deliberate swipes.
int raceLaneAfterSwipe({
  required int lane,
  required double distance,
  required double velocity,
}) {
  final direction = distance.abs() > 28
      ? distance
      : velocity.abs() > 250
          ? velocity
          : 0.0;
  if (direction == 0) return lane.clamp(0, 2).toInt();
  return (lane + (direction < 0 ? 1 : -1)).clamp(0, 2).toInt();
}

Material _mat(Color c, {double metal = .3, double rough = .4}) =>
  PhysicallyBasedMaterial()
    ..baseColorFactor = vm.Vector4(c.r, c.g, c.b, 1)
    ..metallicFactor = metal
    ..roughnessFactor = rough;

class Real3DSpeedRacePage extends StatefulWidget {
  const Real3DSpeedRacePage({super.key, required this.onScore, this.stage = 1});
  final ValueChanged<int> onScore;
  final int stage;
  @override State<Real3DSpeedRacePage> createState() => _Real3DSpeedRacePageState();
}
class _Real3DSpeedRacePageState extends State<Real3DSpeedRacePage> with WidgetsBindingObserver {
  Timer? _timer;
  int _lane = 1, _hazard = 0, _score = 0, _time = 45, _nitro = 100, _combo = 0;
  int _tickCount = 0, _boostTicks = 0, _hazardSequenceIndex = 0;
  double _hazardZ = -13;
  bool _running = false, _done = false, _paused = false, _pausedByLifecycle = false;
  bool _openingGoldHub = false;
  int _renderQuality = 3, _activeRenderTier = 1, _bestScore = 0;
  int _qualitySampleCount = 0;
  double _qualityDeltaSum = 0;
  String _message = 'برای شروع مسابقه آماده‌ای؟';
  double _yaw = 0;
  double _swipeDistance = 0;
  late final _road = _mat(
    widget.stage % 4 == 2 ? const Color(0xFF28243A) :
    widget.stage % 4 == 3 ? const Color(0xFF1D3038) :
    widget.stage % 4 == 0 ? const Color(0xFF332A25) : const Color(0xFF202633),
    rough: .8,
  );
  late final _goldMat = _mat(_gold, metal: .9, rough: .2);
  late final _barrierMat = _mat(
    widget.stage % 4 == 2 ? const Color(0xFFB68AE8) :
    widget.stage % 4 == 3 ? const Color(0xFF72D6DE) :
    widget.stage % 4 == 0 ? const Color(0xFFD18B52) : const Color(0xFFD7A94F),
    metal: .75, rough: .28,
  );
  late final _buildingMat = _mat(
    widget.stage % 4 == 2 ? const Color(0xFF443A58) :
    widget.stage % 4 == 3 ? const Color(0xFF30454A) :
    widget.stage % 4 == 0 ? const Color(0xFF554033) : const Color(0xFF30394A),
    metal: .45, rough: .6,
  );
  late final _windowMat = _mat(
    widget.stage % 4 == 3 ? const Color(0xFF8DE8E8) : const Color(0xFFB5A6E8),
    metal: .5, rough: .2,
  );
  late final _red = _mat(const Color(0xFFE83F5B), metal: .8, rough: .2);
  late final _blue = _mat(const Color(0xFF32BDE0), metal: .8, rough: .2);
  late final _orange = _mat(const Color(0xFFFF8A35));
  late final _black = _mat(const Color(0xFF10131D), metal: .6);
  late final _white = _mat(const Color(0xFFE9E6DE));
  final _roadGeo = CuboidGeometry(vm.Vector3(8, .18, 24));
  final _lineGeo = CuboidGeometry(vm.Vector3(.06, .025, 1.1));
  final _body = CuboidGeometry(vm.Vector3(.95, .42, 1.75));
  final _cabin = CuboidGeometry(vm.Vector3(.68, .34, .78));
  final _wheel = CylinderGeometry(bottomRadius: .19, topRadius: .19, height: .14);
  final _barrier = CuboidGeometry(vm.Vector3(.25, .55, 1.1));
  final _buildingGeo = CuboidGeometry(vm.Vector3(1.15, 2.5, 1.35));
  final _windowGeo = CuboidGeometry(vm.Vector3(.06, .58, .48));

  List<Widget> _car(double x, double z, Material color) => [
    SceneNode(position: vm.Vector3(x, .12, z), children: [
      SceneMesh(geometry: _body, material: color, position: vm.Vector3(0, .28, 0)),
      SceneMesh(geometry: _cabin, material: _black, position: vm.Vector3(0, .66, -.12)),
      for (final wx in [-.5, .5])
        for (final wz in [-.55, .55])
          SceneMesh(geometry: _wheel, material: _black, position: vm.Vector3(wx, .16, wz)),
      SceneMesh(geometry: _lineGeo, material: _goldMat, position: vm.Vector3(0, .51, .82)),
    ]),
  ];
  List<Widget> _scene() {
    final nodes = <Widget>[
      SceneNode(components: [DirectionalLightComponent(DirectionalLight(
        direction: vm.Vector3(-.55, -1, -.7), color: vm.Vector3(1, .84, .68),
        intensity: 3.2, castsShadow: true, shadowCascadeCount: 1,
        shadowMapResolution: 768, shadowMaxDistance: 28,
      ))]),
      SceneMesh(geometry: _roadGeo, material: _road, position: vm.Vector3(0, -.16, -5)),
    ];
    for (var z = -15; z < 8; z += 2) {
      for (final x in [-1.35, 1.35]) {
        nodes.add(SceneMesh(geometry: _lineGeo, material: _white, position: vm.Vector3(x, -.05, z.toDouble())));
      }
    }
    for (var z = -14; z < 8; z += 4) {
      for (final x in [-4.05, 4.05]) {
        nodes.add(SceneMesh(geometry: _barrier, material: _barrierMat, position: vm.Vector3(x, .12, z.toDouble())));
      }
    }
    for (var i = 0; i < 4; i++) {
      for (final side in [-1.0, 1.0]) {
        nodes.add(SceneNode(
          position: vm.Vector3(side * 5.15, 0, -13.0 + i * 6.0),
          children: [
            SceneMesh(geometry: _buildingGeo, material: _buildingMat, position: vm.Vector3(0, 1.25, 0)),
            SceneMesh(geometry: _windowGeo, material: _windowMat, position: vm.Vector3(-side * .61, 1.48, .22)),
          ],
        ));
      }
    }
    nodes.addAll(_car(_hazard * 2.7 - 2.7, _hazardZ, _orange));
    nodes.addAll(_car(_lane * 2.7 - 2.7, 2.5, _red));
    nodes.addAll(_car(2.7, -10.5, _blue));
    return nodes;
  }
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_restoreRaceSettings());
  }

  String get _raceBestScoreKey {
    final ownerId = ApiService.instance.currentUser?['id']?.toString();
    final scope = ownerId == null || ownerId.isEmpty
        ? 'guest'
        : base64Url.encode(utf8.encode(ownerId)).replaceAll('=', '');
    return 'gapino.speed_race.best.$scope.stage_${widget.stage}';
  }

  Future<void> _restoreRaceSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final quality = await _loadRenderQuality();
      final scopedKey = _raceBestScoreKey;
      var best = prefs.getInt(scopedKey);
      // Older unscoped records are imported only into the guest profile.
      // They are never exposed to authenticated accounts.
      if (best == null && scopedKey.contains('.guest.')) {
        best = prefs.getInt('gapino.speed_race.best.stage_${widget.stage}') ?? 0;
        if (best > 0) await prefs.setInt(scopedKey, best);
      }
      if (!mounted) return;
      setState(() {
        _renderQuality = quality;
        _activeRenderTier = quality == 3 ? 1 : quality;
        _bestScore = best ?? 0;
      });
    } catch (_) {
      // The game remains playable with its balanced in-memory defaults.
    }
  }

  Future<void> _changeRenderQuality(int value) async {
    setState(() {
      _renderQuality = value;
      if (value < 3) _activeRenderTier = value;
      _qualitySampleCount = 0;
      _qualityDeltaSum = 0;
    });
    try { await _saveRenderQuality(value); } catch (_) {}
  }

  void _onSceneTick(Duration elapsed, double deltaSeconds) {
    if (_renderQuality != 3 || !mounted) return;
    _qualitySampleCount++;
    _qualityDeltaSum += deltaSeconds;
    if (_qualitySampleCount < 60) return;
    final averageFrameSeconds = _qualityDeltaSum / _qualitySampleCount;
    var nextTier = _activeRenderTier;
    if (nextTier == 2 && averageFrameSeconds > .020) {
      nextTier = 1;
    } else if (nextTier == 1 && averageFrameSeconds > .026) {
      nextTier = 0;
    } else if (nextTier == 0 && averageFrameSeconds < .016) {
      nextTier = 1;
    } else if (nextTier == 1 && averageFrameSeconds < .015) {
      nextTier = 2;
    }
    _qualitySampleCount = 0;
    _qualityDeltaSum = 0;
    if (nextTier != _activeRenderTier) setState(() => _activeRenderTier = nextTier);
  }

  Future<void> _saveRaceBestScore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _raceBestScoreKey;
      final previous = prefs.getInt(key) ?? 0;
      final next = math.max(previous, _score).toInt();
      await prefs.setInt(key, next);
      if (mounted && next != _bestScore) setState(() => _bestScore = next);
    } catch (_) {}
  }

  double get _renderPixelRatio => _activeRenderTier == 0 ? .62 : _activeRenderTier == 2 ? 1.0 : .82;
  double get _renderMaxFrameRate => _renderQuality == 3 ? 60 : _activeRenderTier == 0 ? 30 : _activeRenderTier == 2 ? 60 : 45;

  Widget _renderQualityControl() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 2,
      children: [
        const Text('کیفیت سه‌بعدی', style: TextStyle(color: Colors.white70, fontSize: 12)),
        DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            value: _renderQuality,
            dropdownColor: const Color(0xFF211C30),
            style: const TextStyle(color: _gold, fontSize: 12),
            items: const [
              DropdownMenuItem(value: 0, child: Text('اقتصادی')),
              DropdownMenuItem(value: 1, child: Text('متعادل')),
              DropdownMenuItem(value: 2, child: Text('بالا')),
              DropdownMenuItem(value: 3, child: Text('خودکار')),
            ],
            onChanged: (value) { if (value != null) unawaited(_changeRenderQuality(value)); },
          ),
        ),
        if (_renderQuality == 3)
          Text(
            'فعال: ${_activeRenderTier == 0 ? 'اقتصادی' : _activeRenderTier == 2 ? 'بالا' : 'متعادل'}',
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
      ],
    ),
  );

  int _nextHazardLane() {
    final direction = widget.stage.isEven ? 1 : 2;
    final lane = (_hazardSequenceIndex * direction + widget.stage - 1) % 3;
    _hazardSequenceIndex++;
    return lane;
  }

  void _start() {
    _timer?.cancel();
    setState(() { _lane=1; _hazard=0; _hazardZ=-13; _score=0; _time=45; _nitro=100; _combo=0; _tickCount=0; _boostTicks=0; _hazardSequenceIndex=0; _yaw=0; _running=true; _done=false; _paused=false; _pausedByLifecycle=false; _message='مسابقه آغاز شد؛ از موانع عبور کن.'; });
    _startRaceLoop();
  }

  void _startRaceLoop() {
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || !_running) return;
      setState(() {
        _tickCount++;
        final boosting = _boostTicks > 0;
        _hazardZ += (boosting ? 8.2 : (5.2 + (widget.stage - 1) * .55)) * .05;
        if (_hazardZ >= 2.0) {
          if (_hazard == _lane) { _finish('برخورد با مانع؛ مسابقه پایان یافت.'); return; }
          _hazard = _nextHazardLane();
          _hazardZ = -13;
          _combo++;
          _score += 25 + math.min(_combo, 8) * 2;
        }
        if (boosting) {
          _boostTicks--;
          if (_tickCount % 2 == 0) _nitro = math.max(0, _nitro - 1);
        } else if (_tickCount % 4 == 0) {
          _nitro = math.min(100, _nitro + 1);
        }
        if (_tickCount % 20 == 0) {
          _time--;
          _score += 5;
        }
        if (_time <= 0) _finish('به خط پایان رسیدی!', completed: true);
      });
    });
  }

  void _pauseRace({bool lifecycle = false}) {
    if (!_running) return;
    _timer?.cancel();
    setState(() {
      _running = false;
      _paused = true;
      _pausedByLifecycle = lifecycle;
      _message = lifecycle
          ? 'با خروج از بازی، مسابقه به‌طور خودکار متوقف شد.'
          : 'مسابقه متوقف شد؛ هر زمان آماده بودی ادامه بده.';
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _pauseRace(lifecycle: true);
    }
  }

  void _resumeRace() {
    if (!_paused || _done) return;
    setState(() {
      _paused = false;
      _pausedByLifecycle = false;
      _running = true;
      _message = 'مسابقه ادامه پیدا کرد.';
    });
    _startRaceLoop();
  }

  void _finish(String why, {bool completed = false}) {
    if (_done || (!_running && !_paused)) return;
    _timer?.cancel();
    _running = false;
    _paused = false;
    _done = true;
    _message = why;
    final reward = raceScoreReward(completed: completed, score: _score);
    if (completed) {
      unawaited(_saveRaceBestScore());
      widget.onScore(reward);
    }
  }
  Future<void> _openGoldHub() async {
    if (_openingGoldHub) return;
    setState(() => _openingGoldHub = true);
    if (_running) _pauseRace();
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => const GoldHubPage(initialTab: 1)),
      );
    } finally {
      if (mounted) setState(() => _openingGoldHub = false);
    }
  }

  void _nitroPress() { if (!_running || _nitro < 20 || _boostTicks > 0) return; setState(() { _boostTicks=10; _message='نیترو فعال شد!'; }); }
  @override void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }
  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    appBar: AppBar(
      title: Text('مسابقه سرعت • سه‌بعدی | مرحله ${_faDigits(widget.stage)}'),
      backgroundColor: const Color(0xFF171525),
      actions: [
        TextButton.icon(
          onPressed: _openingGoldHub ? null : _openGoldHub,
          icon: const Icon(Icons.add_shopping_cart_rounded, color: _gold),
          label: const Text('خرید سکه', style: TextStyle(color: _gold)),
        ),
      ],
    ),
    body: GapinoAtmosphere(
      palette: GapinoPalette.speed,
      child: SafeArea(child: Column(children: [
      Padding(padding: const EdgeInsets.all(12), child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        _stat('امتیاز', _score.toString()), _stat('زمان', _time.toString()), _stat('رکورد', _bestScore.toString()),
      ])),
      _renderQualityControl(),
      Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: ColoredBox(color: const Color(0xFF141A27), child: GestureDetector(
          onPanStart: (_) => _swipeDistance = 0,
          onPanUpdate: (d) => setState(() {
            _swipeDistance += d.delta.dx;
            _yaw = (_yaw + d.delta.dx * .003).clamp(-.25, .25);
          }),
          onPanEnd: (details) {
            if (_running) {
              final nextLane = raceLaneAfterSwipe(
                lane: _lane,
                distance: _swipeDistance,
                velocity: details.velocity.pixelsPerSecond.dx,
              );
              if (nextLane != _lane) setState(() => _lane = nextLane);
            }
            _swipeDistance = 0;
          },
          child: SceneView.declarative(
            exposure: 1.15, renderMode: SceneRenderMode.continuous, pixelRatio: _renderPixelRatio,
            maxFrameRate: _renderMaxFrameRate,
            onTick: _onSceneTick,
            cameraBuilder: (_) => PerspectiveCamera(
              fovRadiansY: 58*math.pi/180,
              position: vm.Vector3(_yaw*5,5.6,10.8), target: vm.Vector3(0,.2,-4),
            ),
            children: _scene(),
          ),
        )),
      ))),
      Padding(padding: const EdgeInsets.all(14), child: Column(children: [
        Text(_message, textAlign: TextAlign.center, style: const TextStyle(color: _gold, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Row(children: List.generate(3, (i) => Expanded(child: Padding(padding: const EdgeInsets.all(4), child: FilledButton(
          onPressed: _running ? () => setState(() => _lane=i) : null,
          style: FilledButton.styleFrom(backgroundColor: _lane==i ? _gold : const Color(0xFF39304F), foregroundColor: Colors.black),
          child: Text('مسیر ' + (i+1).toString()),
        ))))),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: _running ? _nitroPress : null, icon: const Icon(Icons.bolt), label: Text('نیترو ' + _nitro.toString() + '%'))),
          const SizedBox(width: 6),
          Expanded(child: OutlinedButton.icon(onPressed: _running ? _pauseRace : (_paused ? _resumeRace : null), icon: Icon(_paused ? Icons.play_arrow_rounded : Icons.pause_rounded), label: Text(_paused ? (_pausedByLifecycle ? 'ادامه بازی' : 'ادامه') : 'توقف'))),
          const SizedBox(width: 6),
          Expanded(child: FilledButton.icon(onPressed: (_running || _paused) ? null : _start, icon: const Icon(Icons.flag), label: Text(_done ? 'دوباره' : 'شروع'))),
        ]),
      ])),
      const GameBrandFooter(),
    ])),
    ),
  );
  Widget _stat(String a,String b)=>Column(children:[Text(a,style:const TextStyle(color:Colors.white54,fontSize:11)),Text(b,style:const TextStyle(color:_gold,fontSize:21,fontWeight:FontWeight.w900))]);
}

class Real3DMysteryCasePage extends StatefulWidget {
  const Real3DMysteryCasePage({super.key, required this.onScore, this.stage = 1});
  final ValueChanged<int> onScore;
  final int stage;
  @override State<Real3DMysteryCasePage> createState()=>_Real3DMysteryCasePageState();
}
class _Real3DMysteryCasePageState extends State<Real3DMysteryCasePage> with WidgetsBindingObserver {
  late final MysteryCaseProgressStore _progressStore =
      MysteryCaseProgressStore(
    ownerId: ApiService.instance.currentUser?['id']?.toString(),
    stage: widget.stage,
  );
  Future<void> _saveQueue = Future<void>.value();
  int _selected=-1,_found=0;
  bool _solved=false;
  bool _casePaused = false;
  bool _progressLoading = true;
  bool _progressSaveFailed = false;
  bool _rewardGranted = false;
  int _renderQuality = 3, _activeRenderTier = 1;
  int _qualitySampleCount = 0;
  double _qualityDeltaSum = 0;
  MysteryCaseEngine _engine = const MysteryCaseEngine();
  MysteryOutcome? _outcome;
  double _yaw=.65,_elevation=5.5,_radius=9.5,_scaleStartRadius=9.5;
  final GlobalKey _mysterySceneKey = GlobalKey();
  Scene? _mysteryScene;
  Camera? _mysteryCamera;
  static const _clueIds = [
    'broken_glass', 'brass_key', 'burned_letter', 'hidden_box',
  ];
  List<(String, String, IconData)> get _clues {
    switch (widget.stage % 4) {
      case 2:
        return [
          ('قطعه ویترین', 'لبه شکسته قطعه، اثر دست تازه و گرد شیشه روی دستکش را نشان می‌دهد.', Icons.broken_image_rounded),
          ('کلید سالن', 'کلید با قفل ویترین اصلی تطبیق دارد و طبق دفتر تحویل، در اختیار کارشناس مجموعه، لیلا، بوده است.', Icons.key_rounded),
          ('برگه ثبت آثار', 'زمان جابه‌جایی اثر با زمان درج‌شده در دفتر ورود هم‌خوانی ندارد.', Icons.description_rounded),
          ('محفظه پشتی', 'الیاف پارچه تیره در محفظه پنهان‌شده با لباس کارشناس مجموعه، لیلا، تطبیق دارد.', Icons.inventory_2_rounded),
        ];
      case 3:
        return [
          ('ظرف آزمایش', 'ترک ظرف و رد دست روی میز، حضور فردی را پس از تعطیلی آزمایشگاه نشان می‌دهد.', Icons.science_rounded),
          ('کارت دسترسی', 'کارت ثبت‌شده برای ورود شبانه به اتاق تجهیزات صادر شده است.', Icons.badge_rounded),
          ('یادداشت سوخته', 'بخش باقی‌مانده یادداشت، زمان تغییر برنامه آزمایش را آشکار می‌کند.', Icons.description_rounded),
          ('کشوی قفل‌شده', 'اثر پارچه روی کشو با لباس نگهبان شیفت شب، سامان، هم‌خوان است.', Icons.inventory_2_rounded),
        ];
      case 0:
        return [
          ('نشان شکسته', 'قطعه شکسته‌شده، اثر تماس تازه و گردوغبار جابه‌جا‌شده دارد.', Icons.broken_image_rounded),
          ('کلید خدمات', 'کلید با قفل ورودی پشتی تطبیق دارد و سابقه تحویل آن ناقص است.', Icons.key_rounded),
          ('گزارش نیم‌سوخته', 'بخش باقی‌مانده گزارش، زمان حضور شبانه را ثبت کرده است.', Icons.description_rounded),
          ('جعبه پنهان', 'الیاف پارچه درون جعبه با لباس مسئول بایگانی، امین، تطبیق دارد.', Icons.inventory_2_rounded),
        ];
      default:
        return [
          ('جام شکسته', 'روی لبه جام اثر انگشت ناقص و تازه ثبت شده است.', Icons.local_bar_rounded),
          ('کلید برنجی', 'کلید با قفل اتاق بایگانی تطبیق دارد.', Icons.key_rounded),
          ('نامه سوخته', 'بخش باقی‌مانده، ورود ساعت ۲۱:۴۰ را ثبت کرده است.', Icons.mail_rounded),
          ('جعبه مخفی', 'الیاف پارچه تیره با لباس مسئول بایگانی هم‌خوانی دارد.', Icons.inventory_2_rounded),
        ];
    }
  }
  late final _floor=_mat(widget.stage % 4 == 2 ? const Color(0xFF252432) : widget.stage % 4 == 3 ? const Color(0xFF1D2930) : widget.stage % 4 == 0 ? const Color(0xFF29231F) : const Color(0xFF1A202B),rough:.8);
  late final _wood=_mat(widget.stage % 4 == 3 ? const Color(0xFF35434A) : widget.stage % 4 == 2 ? const Color(0xFF51402D) : const Color(0xFF4B3025));
  late final _brass=_mat(widget.stage % 4 == 3 ? const Color(0xFF9CB7BD) : const Color(0xFFD7A94F),metal:.92,rough:.18);
  late final _glass=_mat(const Color(0xFF8CD5DC),metal:.55,rough:.12);
  late final _card=_mat(const Color(0xFF6FB8C9),metal:.35,rough:.3);
  late final _paper=_mat(const Color(0xFFD8C9A5),rough:.9);
  late final _red=_mat(const Color(0xFF8B263B));
  late final _floorGeo=CuboidGeometry(vm.Vector3(8,.25,8));
  late final _tableGeo=CuboidGeometry(vm.Vector3(3.4,.22,2.2));
  late final _leg=CuboidGeometry(vm.Vector3(.18,1.1,.18));
  late final _box=CuboidGeometry(vm.Vector3(.65,.38,.55));
  late final _drawerGeo=CuboidGeometry(vm.Vector3(.82,.48,.62));
  late final _artifactGeo=CuboidGeometry(vm.Vector3(.48,.16,.42));
  late final _signGeo=CuboidGeometry(vm.Vector3(.52,.08,.34));
  late final _accessCardGeo=CuboidGeometry(vm.Vector3(.56,.035,.38));
  late final _sheet=CuboidGeometry(vm.Vector3(.72,.035,.52));
  late final _key=CylinderGeometry(bottomRadius:.11,topRadius:.11,height:.5);
  late final _cup=CylinderGeometry(bottomRadius:.19,topRadius:.13,height:.45);
  late final _orb=SphereGeometry(radius:.24);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_restoreProgress());
    unawaited(_restoreMysteryRenderQuality());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _saveProgress();
    }
  }

  Future<void> _restoreMysteryRenderQuality() async {
    try {
      final quality = await _loadRenderQuality();
      if (mounted) setState(() {
        _renderQuality = quality;
        _activeRenderTier = quality == 3 ? 1 : quality;
      });
    } catch (_) {}
  }

  Future<void> _changeMysteryRenderQuality(int value) async {
    setState(() {
      _renderQuality = value;
      if (value < 3) _activeRenderTier = value;
      _qualitySampleCount = 0;
      _qualityDeltaSum = 0;
    });
    try { await _saveRenderQuality(value); } catch (_) {}
  }

  void _onSceneTick(Duration elapsed, double deltaSeconds) {
    if (_renderQuality != 3 || !mounted) return;
    _qualitySampleCount++;
    _qualityDeltaSum += deltaSeconds;
    if (_qualitySampleCount < 60) return;
    final averageFrameSeconds = _qualityDeltaSum / _qualitySampleCount;
    var nextTier = _activeRenderTier;
    if (nextTier == 2 && averageFrameSeconds > .020) {
      nextTier = 1;
    } else if (nextTier == 1 && averageFrameSeconds > .026) {
      nextTier = 0;
    } else if (nextTier == 0 && averageFrameSeconds < .016) {
      nextTier = 1;
    } else if (nextTier == 1 && averageFrameSeconds < .015) {
      nextTier = 2;
    }
    _qualitySampleCount = 0;
    _qualityDeltaSum = 0;
    if (nextTier != _activeRenderTier) setState(() => _activeRenderTier = nextTier);
  }

  double get _renderPixelRatio => _activeRenderTier == 0 ? .62 : _activeRenderTier == 2 ? 1.0 : .82;
  double get _renderMaxFrameRate => _renderQuality == 3 ? 60 : _activeRenderTier == 0 ? 30 : _activeRenderTier == 2 ? 60 : 45;

  Widget _renderQualityControl() => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const Text('کیفیت سه‌بعدی', style: TextStyle(color: Colors.white70, fontSize: 12)),
      const SizedBox(width: 8),
      DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: _renderQuality,
          dropdownColor: const Color(0xFF211C30),
          style: const TextStyle(color: _gold, fontSize: 12),
          items: const [
            DropdownMenuItem(value: 0, child: Text('اقتصادی')),
            DropdownMenuItem(value: 1, child: Text('متعادل')),
            DropdownMenuItem(value: 2, child: Text('بالا')),
            DropdownMenuItem(value: 3, child: Text('خودکار')),
          ],
          onChanged: (value) { if (value != null) unawaited(_changeMysteryRenderQuality(value)); },
        ),
      ),
      if (_renderQuality == 3) ...[
        const SizedBox(width: 8),
        Text(
          'فعال: ${_activeRenderTier == 0 ? 'اقتصادی' : _activeRenderTier == 2 ? 'بالا' : 'متعادل'}',
          style: const TextStyle(color: Colors.white54, fontSize: 11),
        ),
      ],
    ],
  );

  Future<void> _restoreProgress() async {
    try {
      final saved = await _progressStore.load();
      if (!mounted) return;
      if (saved != null && saved['version'] == 1) {
        final rawEngine = saved['engine'];
        if (rawEngine is Map<String, dynamic>) {
          final restored = MysteryCaseEngine.fromMap(rawEngine);
          final evaluatedOutcome = restored.evaluate(
            difficulty: widget.stage,
            stage: widget.stage,
          );
          setState(() {
            _engine = restored;
            _found = _clueIds.asMap().entries.fold<int>(
              0,
              (mask, entry) => restored.collectedEvidence.contains(entry.value)
                  ? mask | (1 << entry.key)
                  : mask,
            );
            _solved = saved['solved'] == true &&
                evaluatedOutcome != MysteryOutcome.incomplete;
            _outcome = _solved ? evaluatedOutcome : null;
            _rewardGranted = saved['rewardGranted'] == true;
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _progressSaveFailed = true);
    } finally {
      if (mounted) setState(() => _progressLoading = false);
    }
  }

  Future<void> _persistProgress(
    MysteryCaseEngine engine,
    bool solved,
    MysteryOutcome? outcome,
    bool rewardGranted,
  ) async {
    try {
      await _progressStore.save(
        engine: engine,
        solved: solved,
        outcome: outcome,
        rewardGranted: rewardGranted,
      );
      if (mounted && _progressSaveFailed) {
        setState(() => _progressSaveFailed = false);
      }
    } catch (_) {
      if (mounted) setState(() => _progressSaveFailed = true);
    }
  }

  void _saveProgress() {
    final engine = _engine;
    final solved = _solved;
    final outcome = _outcome;
    final rewardGranted = _rewardGranted;
    _saveQueue = _saveQueue
        .catchError((_) {})
        .then((_) => _persistProgress(engine, solved, outcome, rewardGranted));
  }

  void _updateEngine(MysteryCaseEngine next) {
    setState(() => _engine = next);
    _saveProgress();
  }

  double get _caseOffsetX => widget.stage % 4 == 2 ? .42 : widget.stage % 4 == 3 ? -.36 : widget.stage % 4 == 0 ? .2 : 0;
  double get _caseOffsetZ => widget.stage % 4 == 2 ? -.24 : widget.stage % 4 == 3 ? .32 : 0;

  List<Widget> _scene()=>[
    SceneNode(components:[DirectionalLightComponent(DirectionalLight(
      direction:vm.Vector3(-.6,-1,-.45),color:vm.Vector3(1,.78,.55),intensity:3.1,
      castsShadow:true,shadowCascadeCount:1,shadowMapResolution:768,shadowMaxDistance:20,
    ))]),
    SceneMesh(geometry:_floorGeo,material:_floor,position:vm.Vector3(0,-.15,0)),
    SceneMesh(geometry:_tableGeo,material:_wood,position:vm.Vector3(_caseOffsetX,.72,_caseOffsetZ)),
    for(final x in [-1.48,1.48]) for(final z in [-.88,.88])
      SceneMesh(geometry:_leg,material:_brass,position:vm.Vector3(x+_caseOffsetX,.1,z+_caseOffsetZ)),
    SceneMesh(
      name:'mystery_clue_broken_glass',
      geometry:widget.stage % 4 == 2 ? _artifactGeo : widget.stage % 4 == 0 ? _signGeo : _cup,
      material:_selected==0?_red:_glass,
      position:vm.Vector3(-.85+_caseOffsetX,1.08,-.15+_caseOffsetZ),
    ),
    SceneMesh(
      name:'mystery_clue_brass_key',
      geometry:widget.stage % 4 == 3 ? _accessCardGeo : _key,
      material:_selected==1?_red:widget.stage % 4 == 3 ? _card : _brass,
      position:vm.Vector3(.12+_caseOffsetX,1.03,-.38+_caseOffsetZ),
    ),
    SceneMesh(name:'mystery_clue_burned_letter',geometry:_sheet,material:_selected==2?_red:_paper,position:vm.Vector3(.8+_caseOffsetX,1.02,.25+_caseOffsetZ)),
    SceneMesh(
      name:'mystery_clue_hidden_box',
      geometry:widget.stage % 4 == 3 ? _drawerGeo : _box,
      material:_selected==3?_red:_wood,
      position:vm.Vector3(1.1+_caseOffsetX,.98,-.65+_caseOffsetZ),
    ),
    SceneMesh(geometry:_orb,material:_brass,position:vm.Vector3(-.1+_caseOffsetX,1.08,.45+_caseOffsetZ)),
  ];
  String get _caseTitle {
    switch (widget.stage % 4) {
      case 2: return 'تالار آثار تاریخی';
      case 3: return 'آزمایشگاه پژوهش';
      case 0: return 'بخش خدمات ساختمان';
      default: return 'اتاق بایگانی';
    }
  }

  int get _evidenceCount =>
      [0, 1, 2, 3].where((i) => (_found & (1 << i)) != 0).length;

  void _pickClue(Offset localPosition) {
    if (_solved || _progressLoading || _casePaused) return;
    final scene = _mysteryScene;
    final camera = _mysteryCamera;
    final renderObject = _mysterySceneKey.currentContext?.findRenderObject();
    if (scene == null || camera == null || renderObject is! RenderBox) return;
    final size = renderObject.size;
    if (size.isEmpty || !renderObject.hasSize) return;
    final ray = camera.screenPointToRay(
      vm.Vector2(localPosition.dx, localPosition.dy),
      Size2D(size.width, size.height),
    );
    final hit = scene.raycast(
      ray,
      where: (node) => node.name.startsWith('mystery_clue_'),
    );
    if (hit == null) return;
    final clueId = hit.node.name.substring('mystery_clue_'.length);
    final index = _clueIds.indexOf(clueId);
    if (index >= 0) _inspect(index);
  }

  void _inspect(int i) {
    if (_solved || _casePaused || (_found & (1<<i))!=0) return;
    setState(() {
      _selected=i;
      _found|=1<<i;
      _engine=_engine.collectEvidence(_clueIds[i]);
    });
    _saveProgress();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveProgress();
    super.dispose();
  }

  Future<void> _pauseCase() async {
    if (_casePaused || _solved) return;
    setState(() => _casePaused = true);
    _saveProgress();
    await _saveQueue.catchError((_) {});
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF211C30),
        title: const Text('پرونده متوقف شد', style: TextStyle(color: _gold)),
        content: const Text('پیشرفت پرونده ذخیره شد. برای ادامه، دکمه زیر را بزن.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('ادامه پرونده'),
          ),
        ],
      ),
    );
    if (mounted) setState(() => _casePaused = false);
  }

  Future<void> _restartCase() async {
    await _saveQueue.catchError((_) {});
    try {
      await _progressStore.clear();
    } catch (_) {
      if (mounted) setState(() => _progressSaveFailed = true);
      return;
    }
    if (!mounted) return;
    setState(() {
      _selected = -1;
      _found = 0;
      _solved = false;
      _outcome = null;
      _engine = const MysteryCaseEngine();
      _progressSaveFailed = false;
    });
  }
  @override Widget build(BuildContext context)=>Scaffold(
    backgroundColor:_bg,
    appBar:AppBar(
      title:Text('پرونده مرموز • سه‌بعدی | مرحله ${_faDigits(widget.stage)}'),
      backgroundColor:const Color(0xFF171525),
      actions:[
        IconButton(
          tooltip: 'توقف موقت',
          icon: const Icon(Icons.pause_circle_outline_rounded, color: _gold),
          onPressed: _solved || _casePaused ? null : () => unawaited(_pauseCase()),
        ),
        TextButton.icon(
          onPressed: _progressLoading ? null : () async {
            _saveProgress();
            await _saveQueue.catchError((_) {});
            if (!mounted) return;
            await Navigator.of(context).push(
              MaterialPageRoute<void>(builder:(_)=>const GoldHubPage(initialTab:1)),
            );
          },
          icon:const Icon(Icons.add_shopping_cart_rounded,color:_gold),
          label:const Text('خرید سکه',style:TextStyle(color:_gold)),
        ),
      ],
    ),
    body: GapinoAtmosphere(
      palette: GapinoPalette.mystery,
      child: _progressLoading
          ? const Center(child:CircularProgressIndicator(color:_gold))
          : SafeArea(child:Column(children:[
      Padding(padding:const EdgeInsets.all(12),child:Text('پرونده ${_faDigits(widget.stage)} • ${_caseTitle}',style:const TextStyle(color:_gold,fontWeight:FontWeight.w900))),
      _renderQualityControl(),
      Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:ClipRRect(
        borderRadius:BorderRadius.circular(24),
        child:GestureDetector(
          onTapUp: (details) => _pickClue(details.localPosition),
          onScaleStart: (_) => _scaleStartRadius = _radius,
          onScaleUpdate: (d) {
            if (_solved || _casePaused) return;
            setState(() {
              _yaw += d.focalPointDelta.dx * .008;
              _elevation = (_elevation - d.focalPointDelta.dy * .012).clamp(3.8, 8.0).toDouble();
              _radius = (_scaleStartRadius / d.scale).clamp(6.5, 13.0).toDouble();
            });
          },
          child:SceneView.declarative(
          key:_mysterySceneKey,
          exposure:1.2,renderMode:SceneRenderMode.continuous,pixelRatio:_renderPixelRatio,
          maxFrameRate:_renderMaxFrameRate,
          onTick:_onSceneTick,
          cameraBuilder:(_){
            final camera = PerspectiveCamera(
              fovRadiansY:58*math.pi/180,
              position:vm.Vector3(math.sin(_yaw)*_radius,_elevation,math.cos(_yaw)*_radius),
              target:vm.Vector3(0,.5,0),
            );
            _mysteryCamera = camera;
            return camera;
          },
          children:[..._scene(), _MysterySceneScopeBridge(onScene: (scene) => _mysteryScene = scene)],
        )),
      ))),
      SingleChildScrollView(child:Padding(padding:const EdgeInsets.all(14),child:Column(children:[
        Text(_solved
            ? (_outcome==MysteryOutcome.correct
                ? 'پرونده با استدلال کامل حل شد؛ امتیاز کامل.'
                : _outcome==MysteryOutcome.partial
                    ? 'نتیجه درست است، اما بخشی از ارتباط شواهد جا مانده.'
                    : 'اتهام با شواهد پرونده سازگار نیست.')
            : 'روی اشیای سه‌بعدی ضربه بزن یا از گزینه‌های پایین برای ثبت مدرک استفاده کن.  (${_evidenceCount}/۴)',
          textAlign:TextAlign.center,style:const TextStyle(color:_gold,fontWeight:FontWeight.w700)),
        if(_progressSaveFailed)
          const Padding(
            padding:EdgeInsets.only(bottom:8),
            child:Text(
              'ذخیره پیشرفت با مشکل روبه‌رو شد؛ پس از بررسی اتصال ذخیره‌سازی دوباره تلاش کن.',
              textAlign:TextAlign.center,
              style:TextStyle(color:Colors.orangeAccent,fontSize:12),
            ),
          ),
        const SizedBox(height:8),
        Wrap(spacing:7,runSpacing:7,children:List.generate(_clues.length,(i){
          final found=(_found&(1<<i))!=0;
          return ChoiceChip(
            selected:_selected==i,
            avatar:Icon(_clues[i].$3,size:17,color:found?_gold:Colors.white70),
            label:Text((found?'✓ ':'')+_clues[i].$1),
            onSelected:_solved || _casePaused?null:(_)=>_inspect(i),
            selectedColor:const Color(0xFF51406F),
            backgroundColor:const Color(0xFF211C30),
            labelStyle:const TextStyle(color:Colors.white),
          );
        })),
        if(_selected>=0) Padding(padding:const EdgeInsets.only(top:8),child:Text(_clues[_selected].$2,textAlign:TextAlign.center,style:const TextStyle(color:Colors.white70))),
        if(_found==15 && !_solved) ...[
          const SizedBox(height:10),
          const Text('اتاق بررسی شواهد • ارتباط مدارک',style:TextStyle(color:_gold,fontWeight:FontWeight.w800)),
          Wrap(spacing:6,runSpacing:4,children:[
            for(final item in const [('timeline','زمان‌بندی'),('access','دسترسی'),('trace','ردپا')])
              ChoiceChip(
                selected:_engine.connectedLinks.contains(item.$1),
                label:Text(item.$2),
                onSelected:!_casePaused && _engine.availableLinks.contains(item.$1)
                    ? (_) => _updateEngine(_engine.connectEvidence(item.$1))
                    : null,
                selectedColor:const Color(0xFF51406F),
                backgroundColor:const Color(0xFF211C30),
                labelStyle:const TextStyle(color:Colors.white),
              ),
          ]),
          const SizedBox(height:6),
          const Text('بازجویی • هر گفت‌وگو با مدرک مرتبط فعال می‌شود:',style:TextStyle(color:Colors.white70)),
          Wrap(spacing:6,runSpacing:4,children:[
            for(final person in const [('archivist','گفت‌وگوی امین'),('analyst','گفت‌وگوی لیلا'),('guard','گفت‌وگوی سامان')])
              ChoiceChip(
                selected:_engine.interviewedSuspects.contains(person.$1),
                label:Text(person.$2),
                onSelected:!_casePaused && _engine.availableInterviews.contains(person.$1)
                    ? (_) => _updateEngine(_engine.interviewSuspect(person.$1))
                    : null,
                selectedColor:const Color(0xFF51406F),
                backgroundColor:const Color(0xFF211C30),
                labelStyle:const TextStyle(color:Colors.white),
              ),
          ]),
          for(final personId in _engine.interviewedSuspects)
            Padding(
              padding:const EdgeInsets.only(top:4),
              child:Text(MysteryCaseEngine.interviewStatements[personId]!,
                textAlign:TextAlign.center,
                style:const TextStyle(color:Colors.white70,fontSize:12)),
            ),
          const SizedBox(height:6),
          const Text('بر اساس شواهد و گفت‌وگوها، فرد مسئول را انتخاب کن:',style:TextStyle(color:Colors.white70)),
          Wrap(spacing:6,children:[
            for(final person in const [('archivist','امین • مسئول بایگانی'),('analyst','لیلا • کارشناس'),('guard','سامان • نگهبان')])
              ChoiceChip(
                selected:_engine.suspectId==person.$1,
                label:Text(person.$2),
                onSelected:!_casePaused && _engine.interviewedSuspects.contains(person.$1)
                    ? (_) => _updateEngine(_engine.selectSuspect(person.$1))
                    : null,
                selectedColor:const Color(0xFF51406F),
                backgroundColor:const Color(0xFF211C30),
                labelStyle:const TextStyle(color:Colors.white),
              ),
          ]),
          const SizedBox(height:6),
          FilledButton.icon(
            onPressed:_casePaused || _solved || _engine.evaluate(difficulty: widget.stage, stage: widget.stage)==MysteryOutcome.incomplete ? null : () async {
              final result = _engine.evaluate(difficulty: widget.stage, stage: widget.stage);
              final outcomeScore = result == MysteryOutcome.correct
                  ? 100 * widget.stage
                  : result == MysteryOutcome.partial ? 45 * widget.stage : 0;
              final grantReward = outcomeScore > 0 && !_rewardGranted;
              setState(() {
                _outcome = result;
                _solved = true;
                if (grantReward) _rewardGranted = true;
              });
              _saveProgress();
              await _saveQueue.catchError((_) {});
              if (mounted && grantReward && !_progressSaveFailed) {
                widget.onScore(outcomeScore);
              }
            },
            icon:const Icon(Icons.gavel_rounded),
            label:const Text('ثبت نتیجه پرونده'),
          ),
        ],
        if(_solved) Text(
          _outcome==MysteryOutcome.correct
              ? 'سه ارتباط شواهد تأیید شد؛ بازجویی و نتیجه‌گیری کامل.'
              : _outcome==MysteryOutcome.partial
                  ? 'مسئول درست شناسایی شد؛ برای امتیاز کامل همه ارتباط‌ها لازم بود.'
                  : 'نتیجه با شواهد موجود تناقض دارد؛ امتیازی ثبت نشد.',
          textAlign:TextAlign.center,
          style:const TextStyle(color:_gold),
        ),
        if(_solved) Padding(
          padding: const EdgeInsets.only(top: 10),
          child: OutlinedButton.icon(
            onPressed: _restartCase,
            icon: const Icon(Icons.replay_rounded),
            label: const Text('شروع دوباره پرونده'),
          ),
        ),
      ]))),
      const GameBrandFooter(),
    ])),
    ),
  );
}

class _MysterySceneScopeBridge extends StatelessWidget {
  const _MysterySceneScopeBridge({required this.onScene});
  final ValueChanged<Scene> onScene;

  @override
  Widget build(BuildContext context) {
    onScene(SceneScope.of(context));
    return const SizedBox.shrink();
  }
}
