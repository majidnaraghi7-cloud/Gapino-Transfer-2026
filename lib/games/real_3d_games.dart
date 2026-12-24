import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart' hide Material;
import 'package:flutter_scene/scene.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'mystery_case_engine.dart';
import '../api_service.dart';
import 'mystery_case_progress_store.dart';

const _bg = Color(0xFF080A13);
const _gold = Color(0xFFFFD27A);
const _speedPink = Color(0xFFFF4FA3);
const _caseBurgundy = Color(0xFF9B3047);

/// Competitive race rewards are granted only for a completed run.
int raceScoreReward({required bool completed, required int score}) =>
    completed ? score : 0;

/// A solved or still-restoring case cannot submit another local reward.
bool canSubmitMysteryResult({
  required bool solved,
  required bool progressLoading,
  required MysteryOutcome outcome,
}) =>
    !solved && !progressLoading && outcome != MysteryOutcome.incomplete;

/// Keeps the strongest completed local race result as the player's personal best.
int raceBestScore({required int current, required int previous}) =>
    current > previous ? current : previous;

/// Mystery Case points are released only after the solved checkpoint is saved.
int mysteryCaseRewardAfterSave({required bool persisted, required int score}) =>
    persisted && score > 0 ? score : 0;

/// Rewards controlled obstacle passes more than distant safe passes.
int racePassReward({required int combo, required int laneDistance}) {
  if (laneDistance < 1 || laneDistance > 2) return 0;
  final chain = combo.clamp(0, 8).toInt();
  return 25 + chain * 2 + (laneDistance == 1 ? 15 : 5);
}

Material _mat(Color c, {double metal = .3, double rough = .4}) =>
  PhysicallyBasedMaterial()
    ..baseColorFactor = vm.Vector4(c.r, c.g, c.b, 1)
    ..metallicFactor = metal
    ..roughnessFactor = rough;

class Real3DSpeedRacePage extends StatefulWidget {
  const Real3DSpeedRacePage({super.key, required this.onScore});
  final ValueChanged<int> onScore;
  @override State<Real3DSpeedRacePage> createState() => _Real3DSpeedRacePageState();
}
class _Real3DSpeedRacePageState extends State<Real3DSpeedRacePage> with WidgetsBindingObserver {
  Timer? _timer;
  int _lane = 1, _hazard = 0, _score = 0, _time = 45, _nitro = 100, _combo = 0;
  int _tickCount = 0, _boostTicks = 0, _bestScore = 0;
  bool _localProgressSaveIssue = false;
  int _racesStarted = 0, _racesCompleted = 0;
  Future<void> _raceStatsSaveQueue = Future<void>.value();
  Future<void> _raceBestScoreSaveQueue = Future<void>.value();
  String? _activeRaceStorageKey;
  String get _bestScoreStorageKey {
    final ownerId = ApiService.instance.currentUser?['id']?.toString();
    final scope = ownerId == null || ownerId.isEmpty ? 'guest' : Uri.encodeComponent(ownerId);
    return 'gapino_speed_race_best_score.$scope';
  }
  double _hazardZ = -13;
  bool _running = false, _done = false;
  String _message = 'برای شروع مسابقه آماده‌ای؟';
  double _yaw = 0;
  double _swipeDistance = 0;
  late final _road = _mat(const Color(0xFF202633), rough: .8);
  late final _goldMat = _mat(_speedPink, metal: .9, rough: .2);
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
        nodes.add(SceneMesh(geometry: _barrier, material: _goldMat, position: vm.Vector3(x, .12, z.toDouble())));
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
    unawaited(_loadBestScore());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.inactive ||
            state == AppLifecycleState.paused ||
            state == AppLifecycleState.detached) &&
        _running) {
      _timer?.cancel();
      if (!mounted) return;
      setState(() {
        _running = false;
        _message = 'مسابقه به دلیل خروج از برنامه متوقف شد؛ برای شروع دوباره آماده‌ای.';
      });
    }
  }

  Future<void> _loadBestScore() async {
    final storageKey = _bestScoreStorageKey;
    final ownerId = ApiService.instance.currentUser?['id']?.toString();
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getInt(storageKey) ?? 0;
      final started = prefs.getInt('$storageKey.started') ?? 0;
      final completed = prefs.getInt('$storageKey.completed') ?? 0;
      if (mounted && ownerId == ApiService.instance.currentUser?['id']?.toString() &&
          storageKey == _bestScoreStorageKey) {
        setState(() {
          _bestScore = saved < 0 ? 0 : saved;
          _racesStarted = started < 0 ? 0 : started;
          _racesCompleted = completed < 0 ? 0 : completed.clamp(0, _racesStarted);
          _localProgressSaveIssue = false;
        });
      }
    } catch (_) {
      if (mounted && storageKey == _bestScoreStorageKey) {
        setState(() => _localProgressSaveIssue = true);
      }
      // A local-record read failure must not prevent a new race.
    }
  }

  Future<void> _saveBestScore(int score, {required String storageKey}) {
    // Serialize best-score writes so a slower earlier save cannot overwrite
    // a newer personal record after back-to-back completed races.
    final scoreSnapshot = score;
    final pending = _raceBestScoreSaveQueue.catchError((_) {}).then((_) async {
      try {
        if (storageKey != _bestScoreStorageKey) return;
        final prefs = await SharedPreferences.getInstance();
        if (storageKey != _bestScoreStorageKey) return;
        final persisted = await prefs.setInt(storageKey, scoreSnapshot);
        if (!persisted) {
          throw StateError('ذخیره رکورد مسابقه در حافظه دستگاه انجام نشد.');
        }
      } catch (_) {
        if (mounted && storageKey == _bestScoreStorageKey) {
          setState(() => _localProgressSaveIssue = true);
        }
        // The current race remains playable if local persistence is unavailable.
      }
    });
    _raceBestScoreSaveQueue = pending;
    return pending;
  }

  Future<void> _saveRaceStats(
    String storageKey, {
    required int started,
    required int completed,
  }) {
    // Capture immutable values, then serialize writes so an older async save
    // cannot finish after and overwrite a newer progression snapshot.
    final startedSnapshot = started;
    final completedSnapshot = completed.clamp(0, startedSnapshot).toInt();
    final pending = _raceStatsSaveQueue.catchError((_) {}).then((_) async {
      try {
        if (storageKey != _bestScoreStorageKey) return;
        final prefs = await SharedPreferences.getInstance();
        if (storageKey != _bestScoreStorageKey) return;
        final startedSaved =
            await prefs.setInt('$storageKey.started', startedSnapshot);
        if (!startedSaved || storageKey != _bestScoreStorageKey) {
          throw StateError('ذخیره آمار مسابقه در حافظه دستگاه انجام نشد.');
        }
        final completedSaved =
            await prefs.setInt('$storageKey.completed', completedSnapshot);
        if (!completedSaved) {
          throw StateError('ذخیره آمار تکمیل مسابقه انجام نشد.');
        }
      } catch (_) {
        if (mounted && storageKey == _bestScoreStorageKey) {
          setState(() => _localProgressSaveIssue = true);
        }
        // Race stats are optional local progression; gameplay remains available.
      }
    });
    _raceStatsSaveQueue = pending;
    return pending;
  }

  void _start() {
    _timer?.cancel();
    _activeRaceStorageKey = _bestScoreStorageKey;
    setState(() { _lane=1; _hazard=0; _hazardZ=-13; _score=0; _time=45; _nitro=100; _combo=0; _tickCount=0; _boostTicks=0; _racesStarted++; _running=true; _done=false; _message='مسابقه آغاز شد؛ از موانع عبور کن.'; });
    unawaited(_saveRaceStats(
      _activeRaceStorageKey!,
      started: _racesStarted,
      completed: _racesCompleted,
    ));
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || !_running) return;
      setState(() {
        _tickCount++;
        final boosting = _boostTicks > 0;
        // The course becomes progressively faster as the finish approaches,
        // keeping later seconds meaningfully harder without a sudden jump.
        final elapsedSeconds = 45 - _time;
        final courseSpeed = 5.2 + (elapsedSeconds * .045).clamp(0.0, 2.0);
        _hazardZ += (boosting ? courseSpeed + 2.4 : courseSpeed) * .05;
        if (_hazardZ >= 2.0) {
          if (_hazard == _lane) { _finish('برخورد با مانع؛ مسابقه پایان یافت.'); return; }
          final laneDistance = (_hazard - _lane).abs();
          _combo++;
          _score += racePassReward(combo: _combo, laneDistance: laneDistance);
          _hazard = math.Random().nextInt(3);
          _hazardZ = -13;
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
  void _finish(String why, {bool completed = false}) {
    if (_done) return;
    _timer?.cancel();
    _running = false;
    _done = true;
    _message = why;
    final reward = raceScoreReward(completed: completed, score: _score);
    final raceStorageKey = _activeRaceStorageKey;
    if (completed && raceStorageKey != null && raceStorageKey == _bestScoreStorageKey) {
      _racesCompleted++;
      unawaited(_saveRaceStats(
        raceStorageKey,
        started: _racesStarted,
        completed: _racesCompleted,
      ));
    }
    final sameAccount = raceStorageKey != null && raceStorageKey == _bestScoreStorageKey;
    if (completed && reward > 0 && sameAccount) {
      final updatedBest = raceBestScore(current: reward, previous: _bestScore);
      if (updatedBest > _bestScore) {
        _bestScore = updatedBest;
        unawaited(_saveBestScore(updatedBest, storageKey: raceStorageKey));
      }
      // Award outside the timer's setState callback to avoid notifying the
      // parent while this game's state is being updated.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && raceStorageKey == _bestScoreStorageKey) widget.onScore(reward);
      });
    }
  }
  void _nitroPress() { if (!_running || _nitro < 20 || _boostTicks > 0) return; setState(() { _boostTicks=10; _message='نیترو فعال شد!'; }); }
  @override void dispose() { WidgetsBinding.instance.removeObserver(this); _timer?.cancel(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    appBar: AppBar(
      title: const Text('مسابقه سرعت • سه‌بعدی'),
      backgroundColor: const Color(0xFF100912),
      actions: [
        IconButton(
          tooltip: 'بازنشانی زاویه دوربین',
          onPressed: () => setState(() => _yaw = 0),
          icon: const Icon(Icons.center_focus_strong_rounded),
        ),
      ],
    ),
    body: SafeArea(child: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 4), child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        _stat('امتیاز', _score.toString()), _stat('رکورد', _bestScore.toString()), _stat('زمان', _time.toString()), _stat('زنجیره', _combo.toString()),
      ])),
      if (_done)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 7, 12, 9),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            decoration: BoxDecoration(
              color: (_time == 0 ? _speedPink : _caseBurgundy).withValues(alpha: .14),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: (_time == 0 ? _speedPink : _caseBurgundy).withValues(alpha: .55)),
            ),
            child: Row(children: [
              Icon(_time == 0 ? Icons.flag_circle_rounded : Icons.car_crash_rounded,
                  color: _time == 0 ? _speedPink : const Color(0xFFE58B9B), size: 25),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_time == 0 ? 'خط پایان؛ مسابقه تکمیل شد' : 'این دور پیش از خط پایان متوقف شد',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
                const SizedBox(height: 3),
                Text('امتیاز این دور: $_score  •  رکورد شخصی: $_bestScore',
                    style: const TextStyle(color: Colors.white70, fontSize: 10)),
              ])),
              if (_time == 0 && _score >= _bestScore)
                const Icon(Icons.workspace_premium_rounded, color: _speedPink, size: 22),
            ]),
          ),
        ),
      if (_localProgressSaveIssue)
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Text(
            'ذخیره پیشرفت روی این دستگاه با مشکل مواجه شد؛ ممکن است رکورد یا آمار مسابقه به‌روز نشده باشد.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.orangeAccent, fontSize: 11),
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('مسابقه‌ها: $_racesStarted', style: const TextStyle(color: Colors.white54, fontSize: 11)),
            const SizedBox(width: 18),
            Text('تکمیل‌شده: $_racesCompleted', style: const TextStyle(color: _speedPink, fontSize: 11, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
      Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: ColoredBox(color: const Color(0xFF160D17), child: GestureDetector(
          onPanStart: (_) => _swipeDistance = 0,
          onPanUpdate: (d) => setState(() {
            _swipeDistance += d.delta.dx;
            _yaw = (_yaw + d.delta.dx * .003).clamp(-.25, .25);
          }),
          onPanEnd: (_) {
            if (_swipeDistance.abs() > 28 && _running) {
              setState(() => _lane = (_lane + (_swipeDistance < 0 ? 1 : -1)).clamp(0, 2).toInt());
            }
            _swipeDistance = 0;
          },
          child: SceneView.declarative(
            exposure: 1.15, renderMode: SceneRenderMode.continuous, pixelRatio: .85,
            cameraBuilder: (_) => PerspectiveCamera(
              fovRadiansY: 58*math.pi/180,
              position: vm.Vector3(_yaw*5,5.6,10.8), target: vm.Vector3(0,.2,-4),
            ),
            children: _scene(),
          ),
        )),
      ))),
      Padding(padding: const EdgeInsets.all(14), child: Column(children: [
        Text(_message, textAlign: TextAlign.center, style: const TextStyle(color: _speedPink, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Row(children: [
          const Icon(Icons.bolt_rounded, color: _speedPink, size: 18),
          const SizedBox(width: 8),
          const Text('شارژ نیترو', style: TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(width: 10),
          Expanded(child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (_nitro / 100).clamp(0.0, 1.0),
              minHeight: 9,
              backgroundColor: Colors.white12,
              valueColor: const AlwaysStoppedAnimation<Color>(_speedPink),
            ),
          )),
          const SizedBox(width: 8),
          Text('$_nitro%', style: const TextStyle(color: _speedPink, fontWeight: FontWeight.bold, fontSize: 12)),
        ]),
        const SizedBox(height: 8),
        Row(children: List.generate(3, (i) => Expanded(child: Padding(padding: const EdgeInsets.all(4), child: FilledButton(
          onPressed: _running ? () => setState(() => _lane=i) : null,
          style: FilledButton.styleFrom(backgroundColor: _lane==i ? _speedPink : const Color(0xFF3A1830), foregroundColor: Colors.black),
          child: Text('مسیر ' + (i+1).toString()),
        ))))),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: _running ? _nitroPress : null, icon: const Icon(Icons.bolt), label: Text('نیترو ' + _nitro.toString() + '%'))),
          const SizedBox(width: 8),
          Expanded(child: FilledButton.icon(onPressed: _running ? null : _start, icon: const Icon(Icons.flag), label: Text(_done ? 'مسابقه دوباره' : 'شروع مسابقه'))),
        ]),
      ])),
    ])),
  );
  Widget _stat(String a,String b)=>Column(children:[Text(a,style:const TextStyle(color:Colors.white54,fontSize:11)),Text(b,style:const TextStyle(color:_speedPink,fontSize:21,fontWeight:FontWeight.w900))]);
}

class Real3DMysteryCasePage extends StatefulWidget {
  const Real3DMysteryCasePage({super.key, required this.onScore});
  final ValueChanged<int> onScore;
  @override State<Real3DMysteryCasePage> createState()=>_Real3DMysteryCasePageState();
}
class _Real3DMysteryCasePageState extends State<Real3DMysteryCasePage> {
  final String? _progressOwnerId =
      ApiService.instance.currentUser?['id']?.toString();
  late final MysteryCaseProgressStore _progressStore =
      MysteryCaseProgressStore(ownerId: _progressOwnerId);
  bool get _isProgressOwnerActive =>
      _progressOwnerId == ApiService.instance.currentUser?['id']?.toString();
  Future<void> _saveQueue = Future<void>.value();
  int _selected=-1,_found=0;
  bool _solved=false;
  bool _progressLoading = true;
  bool _progressSaveFailed = false;
  MysteryCaseEngine _engine = const MysteryCaseEngine();
  MysteryOutcome? _outcome;
  double _yaw=.65,_elevation=5.5,_radius=9.5,_scaleStartRadius=9.5;
  static const _clueIds = [
    'broken_glass', 'brass_key', 'burned_letter', 'hidden_box',
  ];
  final _clues=[
    ('جام شکسته','روی لبه جام اثر انگشت ناقص و تازه ثبت شده است.',Icons.local_bar_rounded),
    ('کلید برنجی','کلید با قفل اتاق بایگانی تطبیق دارد.',Icons.key_rounded),
    ('نامه سوخته','بخش باقی‌مانده، ورود ساعت ۲۱:۴۰ را ثبت کرده است.',Icons.mail_rounded),
    ('جعبه مخفی','الیاف پارچه تیره با لباس مسئول بایگانی هم‌خوانی دارد.',Icons.inventory_2_rounded),
  ];
  late final _floor=_mat(const Color(0xFF1A202B),rough:.8);
  late final _wood=_mat(const Color(0xFF4B3025));
  late final _brass=_mat(const Color(0xFFD7A94F),metal:.92,rough:.18);
  late final _glass=_mat(const Color(0xFF8CD5DC),metal:.55,rough:.12);
  late final _paper=_mat(const Color(0xFFD8C9A5),rough:.9);
  late final _red=_mat(const Color(0xFF8B263B));
  late final _floorGeo=CuboidGeometry(vm.Vector3(8,.25,8));
  late final _tableGeo=CuboidGeometry(vm.Vector3(3.4,.22,2.2));
  late final _leg=CuboidGeometry(vm.Vector3(.18,1.1,.18));
  late final _box=CuboidGeometry(vm.Vector3(.65,.38,.55));
  late final _sheet=CuboidGeometry(vm.Vector3(.72,.035,.52));
  late final _key=CylinderGeometry(bottomRadius:.11,topRadius:.11,height:.5);
  late final _cup=CylinderGeometry(bottomRadius:.19,topRadius:.13,height:.45);
  late final _orb=SphereGeometry(radius:.24);
  @override
  void initState() {
    super.initState();
    unawaited(_restoreProgress());
  }

  Future<void> _restoreProgress() async {
    try {
      final saved = await _progressStore.load();
      if (!mounted || !_isProgressOwnerActive ||
          saved == null || saved['version'] != 1) return;
      final rawEngine = saved['engine'];
      if (rawEngine is! Map<String, dynamic>) return;
      final restored = MysteryCaseEngine.fromMap(rawEngine);
      if (!mounted) return;
      setState(() {
        _engine = restored;
        _found = _clueIds.asMap().entries.fold<int>(
          0,
          (mask, entry) => restored.collectedEvidence.contains(entry.value)
              ? mask | (1 << entry.key)
              : mask,
        );
        _solved = saved['solved'] == true &&
            restored.evaluate() != MysteryOutcome.incomplete;
        final evaluatedOutcome = restored.evaluate();
        _outcome = _solved ? evaluatedOutcome : null;
      });
    } catch (_) {
      if (mounted) setState(() => _progressSaveFailed = true);
    } finally {
      if (mounted) setState(() => _progressLoading = false);
    }
  }

  Future<bool> _saveProgress() {
    if (!_isProgressOwnerActive) return Future<bool>.value(false);
    final engine = _engine;
    final solved = _solved;
    final outcome = _outcome;
    // Keep writes ordered and recheck ownership when the queued write starts.
    // A page left open across an account switch must not save or reward the
    // newly active account with the previous account's gameplay session.
    final pendingSave = _saveQueue.catchError((_) {}).then((_) {
      if (!_isProgressOwnerActive) {
        throw StateError('حساب کاربری هنگام ذخیره پیشرفت تغییر کرده است.');
      }
      return _progressStore.save(
        engine: engine,
        solved: solved,
        outcome: outcome,
      );
    });
    _saveQueue = pendingSave;
    return pendingSave.then((_) {
      if (!_isProgressOwnerActive) return false;
      if (mounted && _progressSaveFailed) {
        setState(() => _progressSaveFailed = false);
      }
      return true;
    }, onError: (Object _) {
      if (mounted && _isProgressOwnerActive && !_progressSaveFailed) {
        setState(() => _progressSaveFailed = true);
      }
      return false;
    });
  }

  void _updateEngine(MysteryCaseEngine next) {
    setState(() => _engine = next);
    unawaited(_saveProgress());
  }

  List<Widget> _scene()=>[
    SceneNode(components:[DirectionalLightComponent(DirectionalLight(
      direction:vm.Vector3(-.6,-1,-.45),color:vm.Vector3(1,.78,.55),intensity:3.1,
      castsShadow:true,shadowCascadeCount:1,shadowMapResolution:768,shadowMaxDistance:20,
    ))]),
    SceneMesh(geometry:_floorGeo,material:_floor,position:vm.Vector3(0,-.15,0)),
    SceneMesh(geometry:_tableGeo,material:_wood,position:vm.Vector3(0,.72,0)),
    for(final x in [-1.48,1.48]) for(final z in [-.88,.88])
      SceneMesh(geometry:_leg,material:_brass,position:vm.Vector3(x,.1,z)),
    SceneMesh(geometry:_cup,material:_selected==0?_red:_glass,position:vm.Vector3(-.85,1.08,-.15)),
    SceneMesh(geometry:_key,material:_selected==1?_red:_brass,position:vm.Vector3(.12,1.03,-.38)),
    SceneMesh(geometry:_sheet,material:_selected==2?_red:_paper,position:vm.Vector3(.8,1.02,.25)),
    SceneMesh(geometry:_box,material:_selected==3?_red:_wood,position:vm.Vector3(1.1,.98,-.65)),
    SceneMesh(geometry:_orb,material:_brass,position:vm.Vector3(-.1,1.08,.45)),
  ];
  void _inspect(int i) {
    if (_progressLoading || _solved || (_found & (1<<i))!=0) return;
    setState(() {
      _selected=i;
      _found|=1<<i;
      _engine=_engine.collectEvidence(_clueIds[i]);
    });
    unawaited(_saveProgress());
  }
  @override Widget build(BuildContext context)=>Scaffold(
    backgroundColor:_bg,
    appBar:AppBar(
      title:const Text('پرونده مرموز • سه‌بعدی'),
      backgroundColor:const Color(0xFF241018),
      actions:[
        IconButton(
          tooltip:'بازنشانی زاویه دید',
          onPressed:()=>setState(() {
            _yaw=.65;
            _elevation=5.5;
            _radius=9.5;
          }),
          icon:const Icon(Icons.center_focus_strong_rounded),
        ),
      ],
    ),
    body:SafeArea(child:Column(children:[
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF3B1925), Color(0xFF1A1118), Color(0xFF100D10)],
            ),
            border: Border.all(color: _caseBurgundy.withValues(alpha: .48)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.folder_special_rounded, color: _caseBurgundy, size: 19),
              const SizedBox(width: 8),
              const Expanded(child: Text('پرونده ۰۱ • اتاق بایگانی', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13))),
              Text('${_engine.progressPercent}٪', style: const TextStyle(color: Color(0xFFE7A0AE), fontWeight: FontWeight.w900)),
            ]),
            const SizedBox(height: 9),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: _engine.progressPercent / 100,
                minHeight: 6,
                backgroundColor: const Color(0xFF47232F),
                valueColor: const AlwaysStoppedAnimation<Color>(_caseBurgundy),
              ),
            ),
            const SizedBox(height: 7),
            Text(_solved ? 'پرونده بررسی و نتیجه ثبت شده است.' : 'چهار مدرک را پیدا کن؛ ارتباط‌ها و گفت‌وگوها مسیر حل پرونده را روشن می‌کنند.',
              style: const TextStyle(color: Colors.white70, fontSize: 10, height: 1.5)),
          ]),
        ),
      ),
      Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:ClipRRect(
        borderRadius:BorderRadius.circular(24),
        child:GestureDetector(
          onScaleStart: (_) => _scaleStartRadius = _radius,
          onScaleUpdate: (d) => setState(() {
            _yaw += d.focalPointDelta.dx * .008;
            _elevation = (_elevation - d.focalPointDelta.dy * .012).clamp(3.8, 8.0).toDouble();
            _radius = (_scaleStartRadius / d.scale).clamp(6.5, 13.0).toDouble();
          }),
          child:SceneView.declarative(
          exposure:1.2,renderMode:SceneRenderMode.continuous,pixelRatio:.9,
          cameraBuilder:(_)=>PerspectiveCamera(
            fovRadiansY:58*math.pi/180,
            position:vm.Vector3(math.sin(_yaw)*_radius,_elevation,math.cos(_yaw)*_radius),
            target:vm.Vector3(0,.5,0),
          ),
          children:_scene(),
        )),
      ))),
      SingleChildScrollView(child:Padding(padding:const EdgeInsets.all(14),child:Column(children:[
        if (_progressLoading)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: _caseBurgundy)),
                SizedBox(width: 9),
                Text('در حال بازیابی پیشرفت قبلی...', style: TextStyle(color: Colors.white70, fontSize: 11)),
              ],
            ),
          ),
        Text(_solved
            ? (_outcome==MysteryOutcome.correct
                ? 'پرونده با استدلال کامل حل شد؛ امتیاز کامل.'
                : _outcome==MysteryOutcome.partial
                    ? 'نتیجه درست است، اما بخشی از ارتباط شواهد جا مانده.'
                    : 'اتهام با شواهد پرونده سازگار نیست.')
            : 'با یک انگشت میز را بچرخان و با دو انگشت بزرگ‌نمایی کن؛ سپس گزینه هر مدرک را انتخاب کن.',
          textAlign:TextAlign.center,style:const TextStyle(color:_caseBurgundy,fontWeight:FontWeight.w700)),
        const SizedBox(height:8),
        Wrap(spacing:7,runSpacing:7,children:List.generate(_clues.length,(i){
          final found=(_found&(1<<i))!=0;
          return ChoiceChip(
            selected:_selected==i,
            avatar:Icon(_clues[i].$3,size:17,color:found?_caseBurgundy:Colors.white70),
            label:Text((found?'✓ ':'')+_clues[i].$1),
            onSelected:(_progressLoading || _solved)?null:(_)=>_inspect(i),
            selectedColor:const Color(0xFF713044),
            backgroundColor:const Color(0xFF2A1720),
            labelStyle:const TextStyle(color:Colors.white),
          );
        })),
        if(_selected>=0) Padding(padding:const EdgeInsets.only(top:8),child:Text(_clues[_selected].$2,textAlign:TextAlign.center,style:const TextStyle(color:Colors.white70))),
        if(_progressSaveFailed)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'بازیابی یا ذخیره پیشرفت با مشکل روبه‌رو شد؛ فضای ذخیره‌سازی دستگاه را بررسی کن.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFFFF9A9A), fontSize: 12),
            ),
          ),
        if (!_progressLoading && !_progressSaveFailed)
          const Padding(
            padding: EdgeInsets.only(top: 7),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.phone_android_rounded, color: Color(0xFF63D6A4), size: 14),
                SizedBox(width: 5),
                Text('پیشرفت روی همین دستگاه ذخیره می‌شود', style: TextStyle(color: Colors.white54, fontSize: 10)),
              ],
            ),
          ),
        if (!_progressLoading) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('پیشرفت تحقیقات', style: TextStyle(color: Colors.white70, fontSize: 12)),
              Text('${_engine.progressPercent}٪', style: const TextStyle(color: _caseBurgundy, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: _engine.progressPercent / 100,
              minHeight: 7,
              backgroundColor: const Color(0xFF39202A),
              valueColor: const AlwaysStoppedAnimation<Color>(_caseBurgundy),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceEvenly,
            spacing: 10,
            runSpacing: 5,
            children: [
              Text('مدارک: ${_engine.collectedEvidence.length}/4',
                  style: const TextStyle(color: Colors.white60, fontSize: 10)),
              Text('ارتباط‌ها: ${_engine.connectedLinks.length}/3',
                  style: const TextStyle(color: Colors.white60, fontSize: 10)),
              Text('مصاحبه‌ها: ${_engine.interviewedSuspects.length}/3',
                  style: const TextStyle(color: Colors.white60, fontSize: 10)),
            ],
          ),
        ],
        if(_found==15 && !_solved) ...[
          const SizedBox(height:10),
          const Text('اتاق بررسی شواهد • ارتباط مدارک',style:TextStyle(color:_caseBurgundy,fontWeight:FontWeight.w800)),
          Wrap(spacing:6,runSpacing:4,children:[
            for(final item in const [('timeline','زمان‌بندی'),('access','دسترسی'),('trace','ردپا')])
              ChoiceChip(
                selected:_engine.connectedLinks.contains(item.$1),
                label:Text(item.$2),
                onSelected:_engine.availableLinks.contains(item.$1)
                    ? (_) => _updateEngine(_engine.connectEvidence(item.$1))
                    : null,
                selectedColor:const Color(0xFF713044),
                backgroundColor:const Color(0xFF2A1720),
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
                onSelected:_engine.availableInterviews.contains(person.$1)
                    ? (_) => _updateEngine(_engine.interviewSuspect(person.$1))
                    : null,
                selectedColor:const Color(0xFF713044),
                backgroundColor:const Color(0xFF2A1720),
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
                onSelected:_engine.interviewedSuspects.contains(person.$1)
                    ? (_) => _updateEngine(_engine.selectSuspect(person.$1))
                    : null,
                selectedColor:const Color(0xFF713044),
                backgroundColor:const Color(0xFF2A1720),
                labelStyle:const TextStyle(color:Colors.white),
              ),
          ]),
          const SizedBox(height:6),
          FilledButton.icon(
            onPressed:canSubmitMysteryResult(
              solved: _solved,
              progressLoading: _progressLoading,
              outcome: _engine.evaluate(),
            ) ? (){
              if (!canSubmitMysteryResult(
                solved: _solved,
                progressLoading: _progressLoading,
                outcome: _engine.evaluate(),
              )) return;
              final evaluatedOutcome = _engine.evaluate();
              setState(() {
                _outcome=evaluatedOutcome;
                _solved=true;
              });
              unawaited(() async {
                final persisted = await _saveProgress();
                if (!mounted) return;
                if (!persisted) {
                  setState(() {
                    _solved = false;
                    _outcome = null;
                  });
                  return;
                }
                final reward = mysteryCaseRewardAfterSave(
                  persisted: persisted,
                  score: _engine.outcomeScore,
                );
                if (reward > 0) widget.onScore(reward);
              }());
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
          style:const TextStyle(color:_caseBurgundy),
        ),
      ]))),
    ])),
  );
}
