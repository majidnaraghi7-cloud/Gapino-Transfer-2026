import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart' hide Material;
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

const _bg = Color(0xFF080A13);
const _gold = Color(0xFFFFD27A);

const _godotChannel = MethodChannel('gapino/godot');

void _clearGodotScoreHandler() {
  _godotChannel.setMethodCallHandler(null);
}

void _showGodotError(BuildContext context, String code, String message) {
  debugPrint('[GAPINO][$code] $message');
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('عملیات بازی ناموفق بود. کد خطا: $code')),
    );
  }
}

Future<void> _launchGodotProof(BuildContext context, ValueChanged<int> onScore) async {
  _godotChannel.setMethodCallHandler((call) async {
    if (call.method != 'scoreSubmitted') {
      debugPrint('[GAPINO][GODOT-CHANNEL-001] Unexpected method: ${call.method}');
      return;
    }
    final score = call.arguments;
    if (score is! int || score < 0) {
      debugPrint('[GAPINO][GODOT-SCORE-001] Invalid score payload: ${call.arguments}');
      return;
    }
    try {
      onScore(score);
    } catch (error, stackTrace) {
      debugPrint('[GAPINO][GODOT-SCORE-002] Score callback failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  });
  try {
    final launched = await _godotChannel.invokeMethod<bool>('launchProof');
    if (launched != true) {
      throw PlatformException(
        code: 'GODOT-LAUNCH-002',
        message: 'Native host did not confirm that the Godot fragment was launched.',
      );
    }
  } on MissingPluginException catch (error, stackTrace) {
    debugPrint('[GAPINO][GODOT-LAUNCH-001] MethodChannel handler is missing: $error');
    debugPrintStack(stackTrace: stackTrace);
    _showGodotError(context, 'GODOT-LAUNCH-001', 'Native Godot host plugin is not registered.');
    rethrow;
  } on PlatformException catch (error, stackTrace) {
    debugPrint('[GAPINO][${error.code}] Native launch failed: ${error.message}');
    debugPrintStack(stackTrace: stackTrace);
    _showGodotError(context, error.code, error.message ?? 'Native launch failed.');
    rethrow;
  } catch (error, stackTrace) {
    debugPrint('[GAPINO][GODOT-LAUNCH-999] Unexpected launch failure: $error');
    debugPrintStack(stackTrace: stackTrace);
    _showGodotError(context, 'GODOT-LAUNCH-999', 'Unexpected launch exception.');
    rethrow;
  }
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
class _Real3DSpeedRacePageState extends State<Real3DSpeedRacePage> {
  Timer? _timer;
  int _lane = 1, _hazard = 0, _score = 0, _time = 45, _nitro = 100, _combo = 0;
  int _tickCount = 0, _boostTicks = 0;
  double _hazardZ = -13;
  bool _running = false, _done = false;
  String _message = 'برای شروع مسابقه آماده‌ای؟';
  double _yaw = 0;
  double _swipeDx = 0;
  late final _road = _mat(const Color(0xFF202633), rough: .8);
  late final _goldMat = _mat(_gold, metal: .9, rough: .2);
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
  void _start() {
    _timer?.cancel();
    setState(() { _lane=1; _hazard=0; _hazardZ=-13; _score=0; _time=45; _nitro=100; _combo=0; _tickCount=0; _boostTicks=0; _running=true; _done=false; _message='مسابقه آغاز شد؛ از موانع عبور کن.'; });
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || !_running) return;
      setState(() {
        _tickCount++;
        final boosting = _boostTicks > 0;
        _hazardZ += (boosting ? 8.2 : 5.2) * .05;
        if (_hazardZ >= 2.0) {
          if (_hazard == _lane) { _finish('برخورد با مانع؛ مسابقه پایان یافت.'); return; }
          _hazard = math.Random().nextInt(3);
          _hazardZ = -13;
          _combo++;
          _score += 25 + math.min(_combo, 8) * 2;
        }
        if (boosting) {
          _boostTicks--;
        } else if (_tickCount % 4 == 0) {
          _nitro = math.min(100, _nitro + 1);
        }
        if (_tickCount % 20 == 0) {
          _time--;
          _score += 5;
        }
        if (_time <= 0) _finish('به خط پایان رسیدی!');
      });
    });
  }
  void _finish(String why) { _timer?.cancel(); _running=false; _done=true; _message=why; widget.onScore(_score); }
  void _nitroPress() {
    if (!_running || _nitro < 20 || _boostTicks > 0) return;
    setState(() {
      _nitro = math.max(0, _nitro - 20);
      _boostTicks = 10;
      _message = 'نیترو فعال شد؛ ۲۰٪ انرژی مصرف شد.';
    });
  }
  @override void dispose() { _timer?.cancel(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    appBar: AppBar(title: const Text('مسابقه سرعت • سه‌بعدی'), backgroundColor: const Color(0xFF171525)),
    body: SafeArea(child: Column(children: [
      Padding(padding: const EdgeInsets.all(12), child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        _stat('امتیاز', _score.toString()), _stat('زمان', _time.toString()), _stat('زنجیره', _combo.toString()),
      ])),
      Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: ColoredBox(color: const Color(0xFF141A27), child: GestureDetector(
          onPanStart: (_) => _swipeDx = 0,
          onPanUpdate: (d) {
            _swipeDx += d.delta.dx;
            setState(() => _yaw = (_yaw + d.delta.dx * .003).clamp(-.25, .25).toDouble());
          },
          onPanEnd: (_) {
            final dx = _swipeDx;
            _swipeDx = 0;
            if (!_running || dx.abs() < 45) return;
            setState(() {
              _lane = (_lane + (dx < 0 ? -1 : 1)).clamp(0, 2).toInt();
              _message = 'مسیر ${_lane + 1} انتخاب شد؛ مراقب مانع بعدی باش.';
            });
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
        Text(_message, textAlign: TextAlign.center, style: const TextStyle(color: _gold, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Row(children: List.generate(3, (i) => Expanded(child: Padding(padding: const EdgeInsets.all(4), child: FilledButton(
          onPressed: _running ? () => setState(() => _lane=i) : null,
          style: FilledButton.styleFrom(backgroundColor: _lane==i ? _gold : const Color(0xFF39304F), foregroundColor: Colors.black),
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
  Widget _stat(String a,String b)=>Column(children:[Text(a,style:const TextStyle(color:Colors.white54,fontSize:11)),Text(b,style:const TextStyle(color:_gold,fontSize:21,fontWeight:FontWeight.w900))]);
}

class Real3DMysteryCasePage extends StatefulWidget {
  const Real3DMysteryCasePage({super.key, required this.onScore});
  final ValueChanged<int> onScore;

  @override
  State<Real3DMysteryCasePage> createState() => _Real3DMysteryCasePageState();
}

class _Real3DMysteryCasePageState extends State<Real3DMysteryCasePage> {
  bool _launching = false;

  @override
  void dispose() {
    _clearGodotScoreHandler();
    super.dispose();
  }

  Future<void> _startRoom13() async {
    if (_launching) return;
    setState(() {
      _launching = true;
    });
    try {
      await _launchGodotProof(context, widget.onScore);
    } catch (error, stackTrace) {
      debugPrint('[GAPINO][GODOT-ENTRY-001] Room 13 entry failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      if (mounted) {
        setState(() => _launching = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    appBar: AppBar(
      title: const Text('پرونده مرموز • اتاق شماره ۱۳'),
      backgroundColor: const Color(0xFF171525),
    ),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF332642),
                  border: Border.all(color: _gold.withValues(alpha: .55), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF9B64E8).withValues(alpha: .22),
                      blurRadius: 28,
                    ),
                  ],
                ),
                child: const Icon(Icons.manage_search_rounded, color: _gold, size: 56),
              ),
              const SizedBox(height: 24),
              const Text(
                'اتاق شماره ۱۳',
                style: TextStyle(color: _gold, fontSize: 27, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 10),
              const Text(
                'شش مدرک را در صحنه سه‌بعدی پیدا کن، سه مظنون را بازجویی کن و با تطبیق اظهارات و شواهد، حکم نهایی را صادر کن.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, height: 1.9, fontSize: 14),
              ),
              const SizedBox(height: 22),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: const Color(0xFF211C30),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _gold.withValues(alpha: .2)),
                ),
                child: const Column(
                  children: [
                    Text('پرونده تحقیقاتی • مرحله اول', style: TextStyle(color: _gold, fontWeight: FontWeight.w800)),
                    SizedBox(height: 7),
                    Text('پیشرفت پرونده روی دستگاه ذخیره می‌شود. نتیجه و امتیاز پس از صدور حکم به گپینو بازگردانده می‌شود.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, height: 1.7, fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _launching ? null : _startRoom13,
                  icon: _launching
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.play_arrow_rounded),
                  label: Text(_launching ? 'در حال آماده‌سازی موتور بازی…' : 'ورود به صحنه تحقیق'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF6D4AA8),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 17),
                    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'این مسیر از نسخه Godot پرونده استفاده می‌کند؛ نمونه چهارمدرکی نمایشی حذف شده است.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white38, fontSize: 11, height: 1.6),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
