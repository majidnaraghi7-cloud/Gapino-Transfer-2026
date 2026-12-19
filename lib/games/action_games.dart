import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

const _gold = Color(0xFFFFC857);
const _purple = Color(0xFF8B45FF);
const _bg = Color(0xFF100D1B);
const _panel = Color(0xFF211A32);


class EndlessChasePage extends StatefulWidget {
  const EndlessChasePage({super.key, required this.onScore, this.onCoins, this.stage = 1});
  final void Function(int) onScore;
  final void Function(int)? onCoins;
  final int stage;
  @override
  State<EndlessChasePage> createState() => _EndlessChasePageState();
}
class _EndlessChasePageState extends State<EndlessChasePage> {
  final _random = Random();
  final List<_ChaseObstacle> _obstacles = [];
  Timer? _timer;
  int _lane = 1, _ticks = 0, _score = 0, _rival = 0, _collectedCoins = 0;
  double _rivalProgress = 0;
  bool _running = false, _finished = false;
  void _start() {
    _timer?.cancel();
    setState(() { _lane=1; _ticks=0; _score=0; _rival=0; _collectedCoins=0; _rivalProgress=0; _obstacles.clear(); _running=true; _finished=false; });
    _timer=Timer.periodic(Duration(milliseconds: max(220,500-widget.stage*45)), (_) {
      if (!mounted || !_running) return;
      setState(() {
        _ticks++;
        for(final o in _obstacles){o.row++;}
        _obstacles.removeWhere((o)=>o.row>6);
        if(_ticks%2==0 && _random.nextInt(100)<min(78,35+widget.stage*5)){
          final l=_random.nextInt(3);
          if(!_obstacles.any((o)=>o.lane==l && o.row<2 && !o.isCoin)) _obstacles.add(_ChaseObstacle(l,0));
        }
        if(_ticks%5==0 && _random.nextInt(100)<72){
          final l=_random.nextInt(3);
          if(!_obstacles.any((o)=>o.lane==l && o.row<2)) _obstacles.add(_ChaseObstacle(l,0,isCoin:true));
        }
        final caughtCoins=_obstacles.where((o)=>o.isCoin && o.row>=6 && o.lane==_lane).length;
        if(caughtCoins>0){
          _collectedCoins+=caughtCoins;
          widget.onCoins?.call(caughtCoins);
          _obstacles.removeWhere((o)=>o.isCoin && o.row>=6 && o.lane==_lane);
        }
        _score++;
        _rivalProgress += .55 + widget.stage * .07;
        _rival = _rivalProgress.floor();
        if(_obstacles.any((o)=>!o.isCoin && o.row>=6 && o.lane==_lane)) _finish();
      });
    });
  }
  void _finish(){_running=false;_finished=true;_timer?.cancel();if(_score>_rival)widget.onScore(_score+20);}
  void _move(int d){if(_running)setState(()=>_lane=(_lane+d).clamp(0,2).toInt());}
  @override
  void dispose(){_timer?.cancel();super.dispose();}
  @override
  Widget build(BuildContext context)=>Scaffold(
    backgroundColor:const Color(0xFF090D19),
    body:SafeArea(child:Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(12,6,12,8),child:Row(children:[
        IconButton(onPressed:()=>Navigator.of(context).maybePop(),icon:const Icon(Icons.arrow_back_ios_new_rounded,color:Colors.white)),
        const Expanded(child:Text('تعقیب بی‌پایان',textAlign:TextAlign.center,style:TextStyle(color:Colors.white,fontSize:19,fontWeight:FontWeight.w900))),
        const Icon(Icons.directions_run_rounded,color:_gold)
      ])),
      Padding(padding:const EdgeInsets.symmetric(horizontal:14),child:Row(children:[
        _chaseStat('امتیاز',_score.toString(),Icons.stars_rounded),
        const SizedBox(width:7),_chaseStat('مرحله',widget.stage.toString(),Icons.flag_rounded),
        const SizedBox(width:7),_chaseStat('رقیب',_rival.toString(),Icons.bolt_rounded),
        const SizedBox(width:7),_chaseStat('سکه',_collectedCoins.toString(),Icons.monetization_on_rounded)
      ])),
      const SizedBox(height:10),
      Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:ClipRRect(
        borderRadius:BorderRadius.circular(25),
        child:GestureDetector(
          behavior:HitTestBehavior.opaque,
          onHorizontalDragEnd:(details){
            final velocity=details.primaryVelocity??0;
            if(velocity.abs()>80) _move(velocity<0?1:-1);
          },
          child:Stack(fit:StackFit.expand,children:[
          CustomPaint(painter:_CityChasePainter(lane:_lane,obstacles:_obstacles,ticks:_ticks,running:_running)),
          if(!_running && !_finished) Container(
            decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.transparent,Colors.black.withValues(alpha:.9)])),
            child:Column(mainAxisAlignment:MainAxisAlignment.end,children:[
              Container(margin:const EdgeInsets.all(20),padding:const EdgeInsets.all(20),
                decoration:BoxDecoration(color:const Color(0xE91A1D31),borderRadius:BorderRadius.circular(24),border:Border.all(color:_gold.withValues(alpha:.65))),
                child:Column(children:[
                  const Icon(Icons.directions_run_rounded,color:_gold,size:42),const SizedBox(height:8),
                  const Text('آماده‌ای برای فرار؟',style:TextStyle(color:Colors.white,fontSize:22,fontWeight:FontWeight.w900)),
                  const SizedBox(height:8),
                  const Text('از خیابان‌های شهر عبور کن، از موانع جاخالی بده و رکوردت را ثبت کن.',textAlign:TextAlign.center,style:TextStyle(color:Colors.white70,height:1.6)),
                  const SizedBox(height:16),
                  const Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
                    _ChaseGuide(icon:Icons.swipe,label:'تغییر مسیر'),
                    _ChaseGuide(icon:Icons.monetization_on,label:'سکه'),
                    _ChaseGuide(icon:Icons.speed,label:'رکورد')
                  ]),
                  const SizedBox(height:18),
                  SizedBox(width:double.infinity,height:54,child:FilledButton.icon(
                    style:FilledButton.styleFrom(backgroundColor:_gold,foregroundColor:const Color(0xFF171321),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16))),
                    onPressed:_start,icon:const Icon(Icons.play_arrow_rounded,size:27),
                    label:const Text('شروع تعقیب',style:TextStyle(fontSize:17,fontWeight:FontWeight.w900))))
                ])),
              const SizedBox(height:12)
            ])),
          if(_finished) Container(color:const Color(0xD9080B17),child:Center(child:Container(
            margin:const EdgeInsets.all(24),padding:const EdgeInsets.all(22),
            decoration:BoxDecoration(color:const Color(0xFF202039),borderRadius:BorderRadius.circular(24),border:Border.all(color:_gold)),
            child:Column(mainAxisSize:MainAxisSize.min,children:[
              const Icon(Icons.emoji_events_rounded,color:_gold,size:48),
              Text(_score>_rival?'فرار موفقیت‌آمیز!':'تعقیب به پایان رسید',style:const TextStyle(color:Colors.white,fontSize:21,fontWeight:FontWeight.bold)),
              Text('امتیاز: $_score | رقیب: $_rival | سکه جمع‌شده: $_collectedCoins',style:const TextStyle(color:Colors.white70)),
              const SizedBox(height:16),FilledButton.icon(onPressed:_start,icon:const Icon(Icons.refresh),label:const Text('تلاش دوباره'))
            ])))),
        ]))))),
      Padding(padding:const EdgeInsets.fromLTRB(22,10,22,14),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
        _chaseControl(Icons.keyboard_arrow_right_rounded,'راست',_running?()=>_move(1):null),
        Text(_running?'با کشیدن انگشت یا دکمه‌ها مسیر را عوض کن':'آماده شروع',style:const TextStyle(color:Colors.white54,fontSize:11)),
        _chaseControl(Icons.keyboard_arrow_left_rounded,'چپ',_running?()=>_move(-1):null)
      ]))
    ])));
}
Widget _chaseStat(String label,String value,IconData icon)=>Expanded(child:Container(
  padding:const EdgeInsets.symmetric(vertical:9,horizontal:7),
  decoration:BoxDecoration(color:const Color(0xFF1B2032),borderRadius:BorderRadius.circular(13)),
  child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[
    Icon(icon,color:_gold,size:16),const SizedBox(width:5),
    Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(value,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w900)),
      Text(label,style:const TextStyle(color:Colors.white54,fontSize:10))
    ])
  ])));
Widget _chaseControl(IconData icon,String label,VoidCallback? onPressed)=>FilledButton.tonal(
  onPressed:onPressed,style:FilledButton.styleFrom(backgroundColor:const Color(0xFF272B43),foregroundColor:Colors.white),
  child:Row(children:[Icon(icon),Text(label)]));
class _ChaseGuide extends StatelessWidget{
  const _ChaseGuide({required this.icon,required this.label});
  final IconData icon;final String label;
  @override Widget build(BuildContext context)=>Column(children:[
    Icon(icon,color:_gold,size:22),const SizedBox(height:4),
    Text(label,style:const TextStyle(color:Colors.white70,fontSize:10))
  ]);
}
class _ChaseObstacle{_ChaseObstacle(this.lane,this.row,{this.isCoin=false});final int lane;int row;final bool isCoin;}
class _CityChasePainter extends CustomPainter{
  _CityChasePainter({required this.lane,required this.obstacles,required this.ticks,required this.running});
  final int lane,ticks;final List<_ChaseObstacle> obstacles;final bool running;
  @override void paint(Canvas canvas,Size size){
    final w=size.width,h=size.height,rect=Offset.zero&size;
    canvas.drawRect(rect,Paint()..shader=const LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Color(0xFF152D49),Color(0xFF40536A),Color(0xFF111827)]).createShader(rect));
    canvas.drawCircle(Offset(w*.78,h*.16),w*.085,Paint()..color=const Color(0xFFFFB45C).withValues(alpha:.8));
    for(int i=0;i<11;i++){
      final bw=w*.105,bh=h*(.18+((i*17)%23)/100),x=i*w/10-bw/2;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x,h*.43-bh,bw,bh),const Radius.circular(3)),Paint()..color=const Color(0xFF111C30));
      final win=Paint()..color=const Color(0xFFFFD18A).withValues(alpha:.5);
      for(int r=0;r<4;r++){canvas.drawRect(Rect.fromLTWH(x+bw*.2,h*.43-bh+10+r*15,bw*.15,5),win);canvas.drawRect(Rect.fromLTWH(x+bw*.62,h*.43-bh+10+r*15,bw*.15,5),win);}
    }
    final road=Path()..moveTo(w*.34,h*.39)..lineTo(w*.66,h*.39)..lineTo(w*1.12,h)..lineTo(-w*.12,h)..close();
    canvas.drawPath(road,Paint()..color=const Color(0xFF252B36));
    final edge=Paint()..color=_gold..strokeWidth=3;
    canvas.drawLine(Offset(w*.34,h*.39),Offset(-w*.12,h),edge);canvas.drawLine(Offset(w*.66,h*.39),Offset(w*1.12,h),edge);
    final dash=Paint()..color=Colors.white54..strokeWidth=2;
    for(int d=1;d<=2;d++){
      final tx=w*(.34+.32*d/3),bx=w*(-.12+1.24*d/3);
      for(int i=0;i<8;i++){final t=((i*.14+(running?(ticks%8)*.012:0))%1);final y=h*(.4+.6*t),x=tx+(bx-tx)*t;canvas.drawLine(Offset(x,y),Offset(x,y+3+t*16),dash);}
    }
    for(final o in obstacles){
      final t=(o.row/7).clamp(0.0,1.0).toDouble(),top=w*(.34+.32*(o.lane+.5)/3),bottom=w*(-.12+1.24*(o.lane+.5)/3);
      final x=top+(bottom-top)*t,y=h*(.42+.52*t),cw=w*(.035+.15*t),ch=cw*1.45;
      if(o.isCoin){
        final radius=w*(.012+.027*t);
        canvas.drawCircle(Offset(x,y),radius+2,Paint()..color=const Color(0xFFFFE6A3).withValues(alpha:.35));
        canvas.drawCircle(Offset(x,y),radius,Paint()..color=_gold);
        canvas.drawCircle(Offset(x,y),radius*.58,Paint()..color=const Color(0xFFB87918));
        canvas.drawCircle(Offset(x,y),radius*.28,Paint()..color=const Color(0xFFFFE6A3));
      }else{
        final r=Rect.fromCenter(center:Offset(x,y),width:cw,height:ch);
        canvas.drawRRect(RRect.fromRectAndRadius(r,Radius.circular(cw*.2)),Paint()..color=const Color(0xFFC94357));
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left+cw*.2,r.top+ch*.2,cw*.6,ch*.24),Radius.circular(cw*.1)),Paint()..color=const Color(0xFF9ED9E9));
      }
    }
    final tx=w*(.34+.32*(lane+.5)/3),bx=w*(-.12+1.24*(lane+.5)/3),px=tx+(bx-tx)*.82,py=h*.83;
    canvas.drawOval(Rect.fromCenter(center:Offset(px,py+22),width:w*.2,height:15),Paint()..color=Colors.black45);
    canvas.drawOval(Rect.fromCenter(center:Offset(px,py-26),width:23,height:27),Paint()..color=const Color(0xFF17243A));
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center:Offset(px,py+2),width:31,height:42),const Radius.circular(10)),Paint()..color=_gold);
    final limb=Paint()..color=const Color(0xFFDBE5F4)..strokeWidth=7..strokeCap=StrokeCap.round;
    canvas.drawLine(Offset(px-7,py+16),Offset(px-14,py+36),limb);canvas.drawLine(Offset(px+7,py+16),Offset(px+14,py+36),limb);
    canvas.drawLine(Offset(px-10,py-2),Offset(px-22,py+8),limb);canvas.drawLine(Offset(px+10,py-2),Offset(px+22,py+8),limb);
    canvas.drawRect(rect,Paint()..shader=RadialGradient(colors:[Colors.transparent,Colors.black38],stops:const [.58,1]).createShader(rect));
  }
  @override bool shouldRepaint(covariant _CityChasePainter old)=>old.lane!=lane||old.ticks!=ticks||old.running!=running||old.obstacles.length!=obstacles.length||old.obstacles.asMap().entries.any((e)=>e.key>=obstacles.length || obstacles[e.key].row!=e.value.row);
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
