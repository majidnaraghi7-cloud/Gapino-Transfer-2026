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

Future<void> _launchGodotProof(BuildContext context, ValueChanged<int> onScore) async {
  _godotChannel.setMethodCallHandler((call) async {
    if (call.method == 'scoreSubmitted' && call.arguments is int) {
      onScore(call.arguments as int);
    }
  });
  try {
    await _godotChannel.invokeMethod<bool>('launchProof');
  } on MissingPluginException {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('موتور Godot در این ساخت آزمایشی متصل نشده است.')),
      );
    }
  } on PlatformException catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('اجرای موتور سه‌بعدی ناموفق بود: ${error.message ?? 'خطای نامشخص'}')),
      );
    }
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
          if (_tickCount % 2 == 0) _nitro = math.max(0, _nitro - 1);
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
  void _nitroPress() { if (!_running || _nitro < 20 || _boostTicks > 0) return; setState(() { _boostTicks=10; _message='نیترو فعال شد!'; }); }
  @override void dispose() { _timer?.cancel(); _clearGodotScoreHandler(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    appBar: AppBar(title: const Text('مسابقه سرعت • سه‌بعدی'), backgroundColor: const Color(0xFF171525), actions: [IconButton(tooltip: 'آزمون موتور Godot', onPressed: () => _launchGodotProof(context, widget.onScore), icon: const Icon(Icons.view_in_ar_rounded))]),
    body: SafeArea(child: Column(children: [
      Padding(padding: const EdgeInsets.all(12), child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        _stat('امتیاز', _score.toString()), _stat('زمان', _time.toString()), _stat('زنجیره', _combo.toString()),
      ])),
      Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: ColoredBox(color: const Color(0xFF141A27), child: GestureDetector(
          onPanUpdate: (d) => setState(() => _yaw=(_yaw+d.delta.dx*.003).clamp(-.25,.25)),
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
  @override State<Real3DMysteryCasePage> createState()=>_Real3DMysteryCasePageState();
}
class _Real3DMysteryCasePageState extends State<Real3DMysteryCasePage> {
  @override void dispose() { _clearGodotScoreHandler(); super.dispose(); }

  int _selected=-1,_found=0;
  bool _solved=false;
  double _yaw=.65,_elevation=5.5,_radius=9.5;
  final _clues=[
    ('جام شکسته','لبه جام اثر انگشت ناقص دارد.',Icons.local_bar_rounded),
    ('کلید برنجی','کلید به قفل اتاق بایگانی می‌خورد.',Icons.key_rounded),
    ('نامه سوخته','بخشی از زمان‌بندی ورود باقی مانده است.',Icons.mail_rounded),
    ('جعبه مخفی','داخل جعبه الیاف پارچه تیره پیدا شد.',Icons.inventory_2_rounded),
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
    if (_solved || (_found & (1<<i))!=0) return;
    setState(() { _selected=i; _found|=1<<i; });
    if (_found==15) { setState(()=>_solved=true); widget.onScore(100); }
  }
  @override Widget build(BuildContext context)=>Scaffold(
    backgroundColor:_bg,
    appBar:AppBar(title:const Text('پرونده مرموز • سه‌بعدی'),backgroundColor:const Color(0xFF171525),actions:[IconButton(tooltip:'آزمون موتور Godot',onPressed:()=>_launchGodotProof(context,widget.onScore),icon:const Icon(Icons.view_in_ar_rounded))]),
    body:SafeArea(child:Column(children:[
      const Padding(padding:EdgeInsets.all(12),child:Text('پرونده ۰۱ • اتاق بایگانی',style:TextStyle(color:_gold,fontWeight:FontWeight.w900))),
      Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:ClipRRect(
        borderRadius:BorderRadius.circular(24),
        child:GestureDetector(onPanUpdate:(d)=>setState((){
          _yaw+=d.delta.dx*.008;
          _elevation=(_elevation-d.delta.dy*.012).clamp(3.8,8.0).toDouble();
        }),child:SceneView.declarative(
          exposure:1.2,renderMode:SceneRenderMode.continuous,pixelRatio:.9,
          cameraBuilder:(_)=>PerspectiveCamera(
            fovRadiansY:58*math.pi/180,
            position:vm.Vector3(math.sin(_yaw)*_radius,_elevation,math.cos(_yaw)*_radius),
            target:vm.Vector3(0,.5,0),
          ),
          children:_scene(),
        )),
      ))),
      Padding(padding:const EdgeInsets.all(14),child:Column(children:[
        Text(_solved?'همه شواهد ثبت شد.':'میز را بچرخان و برای ثبت هر مدرک، گزینه آن را انتخاب کن.',
          textAlign:TextAlign.center,style:const TextStyle(color:_gold,fontWeight:FontWeight.w700)),
        const SizedBox(height:8),
        Wrap(spacing:7,runSpacing:7,children:List.generate(_clues.length,(i){
          final found=(_found&(1<<i))!=0;
          return ChoiceChip(
            selected:_selected==i,
            avatar:Icon(_clues[i].$3,size:17,color:found?_gold:Colors.white70),
            label:Text((found?'✓ ':'')+_clues[i].$1),
            onSelected:_solved?null:(_)=>_inspect(i),
            selectedColor:const Color(0xFF51406F),
            backgroundColor:const Color(0xFF211C30),
            labelStyle:const TextStyle(color:Colors.white),
          );
        })),
        if(_selected>=0) Padding(padding:const EdgeInsets.only(top:8),child:Text(_clues[_selected].$2,textAlign:TextAlign.center,style:const TextStyle(color:Colors.white70))),
        if(_solved) const Text('مرحله بازجویی و نتیجه‌گیری در مرحله بعد تکمیل می‌شود.',style:TextStyle(color:_gold)),
      ])),
    ])),
  );
}
