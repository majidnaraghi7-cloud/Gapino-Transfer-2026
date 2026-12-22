import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

class HighwayRacingPage extends StatefulWidget {
 const HighwayRacingPage({super.key,required this.onScore,this.stage=1});
 final void Function(int) onScore; final int stage;
 @override State<HighwayRacingPage> createState()=>_HighwayRacingPageState();
}
class _Obstacle { _Obstacle(this.lane,this.y); int lane; double y; }
class _HighwayRacingPageState extends State<HighwayRacingPage>{
 static const gold=Color(0xFFFFC857),bg=Color(0xFF0B0A12),panel=Color(0xFF211A32);
 final rng=Random(); final obstacles=<_Obstacle>[];
 Timer? timer; int lane=1,score=0,seconds=45,nitro=100,heat=0,overtakes=0,combo=0,credits=0,car=0,engine=0;
 double offset=0; bool running=false,finished=false,boost=false;
 String message='سه مسیر پیش روست؛ با تغییر خط، از خودروها سبقت بگیر.';
 final cars=['شهاب قرمز','گرندتورر آبی','نایت‌فال مشکی'];
 @override void dispose(){timer?.cancel();super.dispose();}
 void start(){timer?.cancel();setState((){obstacles..clear()..addAll([_Obstacle(0,.2),_Obstacle(2,.58)]);lane=1;score=0;seconds=45;nitro=100;heat=0;overtakes=0;combo=0;boost=false;finished=false;running=true;message='مسابقه آغاز شد؛ مسیر را هوشمندانه انتخاب کن.';});
 int beat=0;timer=Timer.periodic(const Duration(milliseconds:250),(_){if(!mounted||!running)return;setState((){beat++;offset=(offset+.04)%1;for(final o in obstacles){o.y+=boost ? 0.075 : 0.045;}final passed=obstacles.where((o)=>o.y>=1).toList();for(final o in passed){obstacles.remove(o);if(o.lane==lane){heat=min(100,heat+22);combo=0;message='برخورد! مسیر را عوض کن.';}else{overtakes++;combo++;score+=12+min(24,combo*3);message='سبقت موفق • کمبو '+combo.toString();}}if(obstacles.length<4&&rng.nextDouble()<.3)obstacles.add(_Obstacle(rng.nextInt(3),-.15));nitro=min(100,nitro+(boost?0:.2));if(boost){nitro=max(0,nitro-1);heat=max(0,heat-1);if(nitro==0)boost=false;}else{heat=max(0,heat-.1);}if(beat%4==0){seconds--;score+=engine;if(seconds<=0)finish('خط پایان!');}if(heat>=100)finish('خودرو آسیب دید؛ مسابقه تمام شد.');});});}
 void finish(String s){if(!running)return;timer?.cancel();running=false;finished=true;boost=false;message=s;if(overtakes>=5){credits+=25+stage*5;widget.onScore(score+overtakes*5);}}
 void move(int v){if(running)setState((){lane=v;});}
 void useNitro(){if(running&&nitro>=20)setState((){nitro-=20;boost=true;message='نیترو فعال شد!';});}
 void drift(){if(running)setState((){score+=10;heat=max(0,heat-18);message='دریفت تمیز؛ تعقیب پلیس عقب افتاد.';});}
 void garage(){if(running)return;showModalBottomSheet<void>(context:context,backgroundColor:panel,builder:(c)=>StatefulBuilder(builder:(c,refresh)=>Padding(padding:const EdgeInsets.all(20),child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('گاراژ نایت‌ران',style:TextStyle(color:gold,fontSize:20)),Text('اعتبار: '+credits.toString()),DropdownButton<int>(value:car,items:List.generate(3,(i)=>DropdownMenuItem(value:i,child:Text(cars[i]))),onChanged:(v){if(v!=null)setState(()=>car=v);refresh((){});}),ListTile(title:Text('موتور سطح '+engine.toString()),trailing:TextButton(onPressed:credits<30?null:(){setState((){credits-=30;engine++;});refresh((){});},child:const Text('۳۰ اعتبار')))]))));}
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:bg,appBar:AppBar(title:const Text('NIGHT RUN  •  مسابقه سرعت'),backgroundColor:panel,actions:[IconButton(onPressed:garage,icon:const Icon(Icons.garage_outlined,color:gold))]),body:SafeArea(child:ListView(padding:const EdgeInsets.all(15),children:[
 Row(children:[metric('امتیاز',score.toString()),metric('سبقت',overtakes.toString()),metric('زمان',seconds.toString())]),const SizedBox(height:12),
 Container(height:370,clipBehavior:Clip.antiAlias,decoration:BoxDecoration(borderRadius:BorderRadius.circular(25),border:Border.all(color:gold.withOpacity(.5)),boxShadow:[BoxShadow(color:gold.withOpacity(.12),blurRadius:24)]),child:Stack(fit:StackFit.expand,children:[CustomPaint(painter:_Road(offset,obstacles,lane,car,boost)),Positioned(top:14,left:14,child:chip('مرحله '+widget.stage.toString())),Positioned(top:14,right:14,child:chip(cars[car])),Positioned(bottom:14,left:14,right:14,child:Row(children:[Expanded(child:meter('نیترو',nitro/100,gold)),const SizedBox(width:12),Expanded(child:meter('تعقیب',heat/100,Colors.redAccent))]))])),
 const SizedBox(height:12),const Text('فرمان مسابقه',style:TextStyle(color:gold,fontWeight:FontWeight.bold)),
 Row(children:List.generate(3,(i)=>Expanded(child:Padding(padding:const EdgeInsets.all(4),child:FilledButton(onPressed:running?()=>move(i):null,style:FilledButton.styleFrom(backgroundColor:lane==i?gold:panel,foregroundColor:lane==i?bg:Colors.white),child:Text('مسیر '+(i+1).toString())))))),
 Row(children:[Expanded(child:OutlinedButton.icon(onPressed:running?useNitro:null,icon:const Icon(Icons.bolt),label:const Text('نیترو'))),const SizedBox(width:8),Expanded(child:OutlinedButton.icon(onPressed:running?drift:null,icon:const Icon(Icons.rotate_right),label:const Text('دریفت')))]),
 Text(message,textAlign:TextAlign.center,style:const TextStyle(color:gold,height:1.7)),
 if(!running)...[if(finished)Text(overtakes>=5?'عملکرد عالی؛ اعتبار گاراژ دریافت کردی.':'برای برد، پنج سبقت سالم ثبت کن.',textAlign:TextAlign.center),FilledButton.icon(key:const ValueKey('startRaceButton'),onPressed:start,icon:const Icon(Icons.flag),label:Text(finished?'مسابقه دوباره':'شروع مسابقه')),OutlinedButton.icon(onPressed:garage,icon:const Icon(Icons.tune),label:const Text('گاراژ و ارتقا'))]
 ])));
 Widget metric(String a,String b)=>Expanded(child:Container(margin:const EdgeInsets.only(right:6),padding:const EdgeInsets.all(11),decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(15),border:Border.all(color:gold.withOpacity(.2))),child:Column(children:[Text(a,style:const TextStyle(color:Colors.white54,fontSize:11)),Text(b,style:const TextStyle(color:gold,fontWeight:FontWeight.w900,fontSize:18))])));
 Widget chip(String s)=>Container(padding:const EdgeInsets.all(8),decoration:BoxDecoration(color:bg.withOpacity(.8),borderRadius:BorderRadius.circular(10),border:Border.all(color:gold.withOpacity(.4))),child:Text(s,style:const TextStyle(color:gold,fontSize:11)));
 Widget meter(String s,double v,Color c)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(s,style:const TextStyle(color:Colors.white70,fontSize:11)),LinearProgressIndicator(value:v.clamp(0.0,1.0).toDouble(),color:c,backgroundColor:Colors.white24,minHeight:7)]);
}
class _Road extends CustomPainter{
 _Road(this.offset,this.obstacles,this.lane,this.car,this.boost);final double offset;final List<_Obstacle> obstacles;final int lane,car;final bool boost;
 @override void paint(Canvas c,Size s){final rect=Offset.zero&s;c.drawRect(rect,Paint()..shader=const LinearGradient(colors:[Color(0xFF23364A),Color(0xFF070810)],begin:Alignment.topCenter,end:Alignment.bottomCenter).createShader(rect));final road=Path()..moveTo(s.width*.36,0)..lineTo(s.width*.64,0)..lineTo(s.width*.98,s.height)..lineTo(s.width*.02,s.height)..close();c.drawPath(road,Paint()..shader=const LinearGradient(colors:[Color(0xFF444550),Color(0xFF12131B)]).createShader(rect));final p=Paint()..color=Colors.white38..strokeWidth=2;for(int i=1;i<3;i++){final x=s.width*(.36+i*.093);c.drawLine(Offset(x,0),Offset(s.width*(.5+(x/s.width-.5)*1.8),s.height),p);}for(int i=0;i<10;i++){final y=((i/10+offset)%1)*s.height;p.color=Colors.white.withOpacity(.4);c.drawLine(Offset(s.width*.5-4,y),Offset(s.width*.5+4,y+18),p);}for(final o in obstacles){carShape(c,Offset(s.width*(.405+o.lane*.095),o.y*s.height),18+o.y*12,Colors.blueGrey.shade200);}carShape(c,Offset(s.width*(.405+lane*.095),s.height*.82),36,car==0?const Color(0xFFE63E55):car==1?const Color(0xFF348CD8):const Color(0xFF252431),glow:boost);}
 void carShape(Canvas c,Offset o,double z,Color color,{bool glow=false}){final r=RRect.fromRectAndRadius(Rect.fromCenter(center:o,width:z,height:z*1.7),Radius.circular(z*.25));if(glow)c.drawRRect(r,Paint()..color=const Color(0xFFFFC857).withOpacity(.5)..maskFilter=const MaskFilter.blur(BlurStyle.normal,14));c.drawRRect(r,Paint()..color=color);c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center:o.translate(0,-z*.2),width:z*.65,height:z*.5),const Radius.circular(5)),Paint()..color=const Color(0xFFB8D8E8));}
 @override bool shouldRepaint(covariant _Road old)=>true;
}