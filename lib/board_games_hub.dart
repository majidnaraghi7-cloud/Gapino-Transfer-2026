import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'games/speed_race.dart';
import 'games/mystery_case.dart';
const ink=Color(0xFF080A13),gold=Color(0xFFFFD27A),cyan=Color(0xFF62D8E8),violet=Color(0xFF8C6BFF);
class BoardGamesHubPage extends StatelessWidget{
 const BoardGamesHubPage({super.key,this.onScore});
 final ValueChanged<int>? onScore;
 @override Widget build(BuildContext c)=>Scaffold(backgroundColor:ink,body:SafeArea(child:ListView(padding:const EdgeInsets.all(20),children:[
 const Text('GAPINO • BOARD CLUB',style:TextStyle(color:cyan,letterSpacing:2,fontWeight:FontWeight.w900)),const SizedBox(height:8),const Text('باشگاه بازی‌های رومیزی',style:TextStyle(fontSize:25,fontWeight:FontWeight.w900,color:gold)),const SizedBox(height:16),
 Container(height:130,padding:const EdgeInsets.all(20),decoration:BoxDecoration(borderRadius:BorderRadius.circular(25),gradient:const LinearGradient(colors:[Color(0xFF45326E),Color(0xFF131C32)]),border:Border.all(color:gold.withValues(alpha:.4)),boxShadow:[BoxShadow(color:violet.withValues(alpha:.25),blurRadius:28,offset:const Offset(0,12))]),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[Text('THE GRAND TABLE',style:TextStyle(color:gold,letterSpacing:2,fontWeight:FontWeight.w900)),SizedBox(height:8),Text('رقابت، تمرکز، هیجان',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),Text('سه بازی کلاسیک با عمق بصری و نورپردازی',style:TextStyle(color:Colors.white70,fontSize:11))])),
 const SizedBox(height:20),_Card('منچ سلطنتی','ROYAL LUDO','تاس بینداز و مهره‌ها را به خانه برسان.',Icons.casino_rounded,const Color(0xFFFF657A),()=>Navigator.push(c,MaterialPageRoute(builder:(_)=>const LudoPage()))),
 _Card('شطرنج کلاسیک','GRAND CHESS','صفحه تمرینی دونفره با مهره‌های برجسته.',Icons.grid_4x4_rounded,cyan,()=>Navigator.push(c,MaterialPageRoute(builder:(_)=>const ChessPage()))),
 _Card('حکم چهارنفره','ROYAL HOKM','کارت‌ها را پخش کن و خال حکم را انتخاب کن.',Icons.style_rounded,gold,()=>Navigator.push(c,MaterialPageRoute(builder:(_)=>const HokmPage()))),
 _Card('مسابقه سرعت','SPEED RACE','رقابت پرهیجان در مسیرهای مسابقه.',Icons.speed_rounded,const Color(0xFFFFA64D),()=>Navigator.push(c,MaterialPageRoute(builder:(_)=>HighwayRacingPage(onScore:onScore??(_){},stage:1)))),
 _Card('پرونده مرموز','MYSTERY CASE','سرنخ‌ها را کنار هم بگذار و راز را کشف کن.',Icons.manage_search_rounded,const Color(0xFFB18CFF),()=>Navigator.push(c,MaterialPageRoute(builder:(_)=>MysteryCasePage(onScore:onScore??(_){ })))),
 ])));
}
class _Card extends StatelessWidget{
 const _Card(this.t,this.en,this.d,this.i,this.color,this.tap);final String t,en,d;final IconData i;final Color color;final VoidCallback tap;
 @override Widget build(BuildContext c)=>Padding(padding:const EdgeInsets.only(bottom:15),child:Material(color:Colors.transparent,child:InkWell(onTap:tap,borderRadius:BorderRadius.circular(24),child:Ink(height:145,padding:const EdgeInsets.all(17),decoration:BoxDecoration(borderRadius:BorderRadius.circular(24),gradient:LinearGradient(begin:Alignment.topRight,end:Alignment.bottomLeft,colors:[color.withValues(alpha:.28),const Color(0xFF1A1D2D),ink]),border:Border.all(color:color.withValues(alpha:.4)),boxShadow:[BoxShadow(color:color.withValues(alpha:.16),blurRadius:23,offset:const Offset(0,9)),const BoxShadow(color:Colors.black45,blurRadius:8,offset:Offset(0,5))]),child:Stack(children:[Positioned(left:-8,bottom:-42,child:Icon(i,size:150,color:color.withValues(alpha:.13))),Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Icon(i,color:color,size:29),const SizedBox(width:12),Text(en,style:TextStyle(color:color,fontSize:9,letterSpacing:1.7,fontWeight:FontWeight.w900)),const Spacer(),Icon(Icons.arrow_outward,color:color)]),const Spacer(),Text(t,style:const TextStyle(fontSize:20,fontWeight:FontWeight.w900)),Text(d,style:const TextStyle(color:Colors.white70,fontSize:11))])])))));
}
Widget _page(String title,Widget body)=>Scaffold(backgroundColor:ink,appBar:AppBar(backgroundColor:ink,title:Text(title,style:const TextStyle(color:gold,fontWeight:FontWeight.w900))),body:SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.all(16),child:body)));
class LudoPage extends StatefulWidget{const LudoPage({super.key});@override State<LudoPage> createState()=>_LudoPageState();}
class _LudoPageState extends State<LudoPage>{
 final rng=math.Random();final red=[-1,-1,-1,-1],blue=[-1,-1,-1,-1];int turn=0,dice=0;String msg='قرمز شروع می‌کند؛ تاس بینداز.';List<int> get active=>turn==0?red:blue;
 void roll(){if(dice>0)return;setState(()=>dice=rng.nextInt(6)+1);setState(()=>msg='مهره‌ای را انتخاب کن.');}
 void move(int i){if(dice==0)return;final p=active[i];if(p<0&&dice!=6)return;if(p>=0&&p+dice>57)return;setState(()=>{active[i]=p<0?0:p+dice,dice=0,turn=1-turn,msg=turn==0?'نوبت قرمز':'نوبت آبی'});}
 @override Widget build(BuildContext c)=>_page('منچ سلطنتی',Column(children:[
 const Text('منچ دونفره محلی • برای ورود به مسیر عدد ۶ لازم است.',style:TextStyle(color:Colors.white60)),const SizedBox(height:18),
 Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:const Color(0xFF171B2B),borderRadius:BorderRadius.circular(24),border:Border.all(color:gold.withValues(alpha:.3)),boxShadow:[const BoxShadow(color:Colors.black54,blurRadius:18,offset:Offset(0,9))]),child:Column(children:[
 Wrap(spacing:12,runSpacing:12,children:List.generate(4,(i)=>InkWell(onTap:()=>move(i),child:Container(width:65,height:65,decoration:BoxDecoration(shape:BoxShape.circle,gradient:LinearGradient(colors:turn==0?[const Color(0xFFFF9AA8),const Color(0xFFB51F48)]:[const Color(0xFF9AEFFF),const Color(0xFF176B9D)]),border:Border.all(color:gold,width:2),boxShadow:[BoxShadow(color:(turn==0?const Color(0xFFFF657A):cyan).withValues(alpha:.3),blurRadius:12,offset:const Offset(0,5))]),child:Center(child:Text(active[i]<0?(i+1).toString():(active[i]+1).toString(),style:const TextStyle(fontSize:19,fontWeight:FontWeight.w900))))))),
 const SizedBox(height:22),GestureDetector(onTap:roll,child:Container(width:86,height:86,decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(20),boxShadow:[BoxShadow(color:gold.withValues(alpha:.3),blurRadius:18,offset:const Offset(0,8))]),child:Center(child:Text(dice==0?'🎲':dice.toString(),style:const TextStyle(color:ink,fontSize:42,fontWeight:FontWeight.w900))))),
 const SizedBox(height:14),Text(msg,style:const TextStyle(color:gold,fontWeight:FontWeight.w900)),const SizedBox(height:12),FilledButton(onPressed:roll,child:const Text('پرتاب تاس')),
 TextButton(onPressed:()=>setState(()=>{red.fillRange(0,4,-1),blue.fillRange(0,4,-1),turn=0,dice=0,msg='بازی از نو آغاز شد.'}),child:const Text('شروع دوباره'))
 ]))
 ]));
}
class ChessPage extends StatefulWidget{const ChessPage({super.key});@override State<ChessPage> createState()=>_ChessPageState();}
class _ChessPageState extends State<ChessPage>{
 static const initial='rnbqkbnrpppppppp................................PPPPPPPPRNBQKBNR';late List<String>b;bool white=true;int? selected;Set<int> targets={};String msg='سفید شروع می‌کند.';
 static const pieces={'K':'♔','Q':'♕','R':'♖','B':'♗','N':'♘','P':'♙','k':'♚','q':'♛','r':'♜','b':'♝','n':'♞'};
 @override void initState(){super.initState();reset();}void reset(){b=initial.split('');white=true;selected=null;targets={};msg='سفید شروع می‌کند.';}
 int side(String p)=>p=='.'?0:p==p.toUpperCase()?1:-1;bool inside(int r,int c)=>r>=0&&r<8&&c>=0&&c<8;
 Set<int> moves(int f){final p=b[f];if(p=='.'||side(p)!=(white?1:-1))return{};final r=f~/8,c=f%8,k=p.toLowerCase(),out=<int>{};void add(int y,int x){if(!inside(y,x))return;final t=y*8+x;if(side(b[t])!=side(p))out.add(t);}
 if(k=='p'){final d=white?-1:1;if(inside(r+d,c)&&b[(r+d)*8+c]=='.'){add(r+d,c);if((white&&r==6)||(!white&&r==1)){if(b[(r+2*d)*8+c]=='.')add(r+2*d,c);}}for(final x in [-1,1])if(inside(r+d,c+x)&&side(b[(r+d)*8+c+x])==-side(p))add(r+d,c+x);}
 else if(k=='n'){for(final d in [[-2,-1],[-2,1],[-1,-2],[-1,2],[1,-2],[1,2],[2,-1],[2,1]])add(r+d[0],c+d[1]);}
 else{final ds=<List<int>>[];if(k=='k'||k=='q'||k=='b')ds.addAll([[-1,-1],[-1,1],[1,-1],[1,1]]);if(k=='k'||k=='q'||k=='r')ds.addAll([[-1,0],[1,0],[0,-1],[0,1]]);for(final d in ds){var y=r+d[0],x=c+d[1];while(inside(y,x)){final t=y*8+x;if(side(b[t])==side(p))break;out.add(t);if(b[t]!='.'||k=='k')break;y+=d[0];x+=d[1];}}}return out;}
 void tap(int i){if(selected==null){if(side(b[i])==(white?1:-1))setState(()=>{selected=i,targets=moves(i)});return;}if(targets.contains(i)){setState(()=>{b[i]=b[selected!];b[selected!]='.';selected=null;targets={};white=!white;msg=white?'نوبت سفید':'نوبت سیاه';});}else setState(()=>{selected=side(b[i])==(white?1:-1)?i:null;targets=selected==null?{}:moves(i);});}
 @override Widget build(BuildContext c)=>_page('شطرنج کلاسیک',Column(children:[
 const Text('صفحه تمرینی دونفره؛ مهره و خانه مقصد را لمس کن.',style:TextStyle(color:Colors.white60)),const SizedBox(height:12),
 Container(padding:const EdgeInsets.all(7),decoration:BoxDecoration(color:const Color(0xFF171B2B),borderRadius:BorderRadius.circular(18),boxShadow:[const BoxShadow(color:Colors.black54,blurRadius:18,offset:Offset(0,8))]),child:AspectRatio(aspectRatio:1,child:GridView.builder(physics:const NeverScrollableScrollPhysics(),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:8),itemCount:64,itemBuilder:(c,i){final light=((i~/8)+i%8).isEven;return GestureDetector(onTap:()=>tap(i),child:Container(decoration:BoxDecoration(gradient:LinearGradient(colors:light?[const Color(0xFFF1DDBA),const Color(0xFFBDA17A)]:[const Color(0xFF70533F),const Color(0xFF34261F)]),border:selected==i?Border.all(color:gold,width:3):targets.contains(i)?Border.all(color:cyan,width:3):null),child:Center(child:Text(pieces[b[i]]??'',style:TextStyle(fontSize:30,color:side(b[i])==1?Colors.white:const Color(0xFF171717),shadows:[Shadow(color:Colors.black.withValues(alpha:.55),blurRadius:3,offset:const Offset(1,2))]))));}))),
 const SizedBox(height:12),Text(msg,style:const TextStyle(color:gold,fontWeight:FontWeight.w900)),const SizedBox(height:8),const Text('این نسخه حرکت پایه مهره‌ها را تمرین می‌دهد؛ کیش و مات، قلعه، آن‌پاسان و ترفیع هنوز تکمیل نشده‌اند.',style:TextStyle(color:Colors.white54,fontSize:11,height:1.7),textAlign:TextAlign.center),TextButton(onPressed:()=>setState(reset),child:const Text('شروع دوباره'))
 ]));
}
class HokmPage extends StatefulWidget{const HokmPage({super.key});@override State<HokmPage> createState()=>_HokmPageState();}
class _HokmPageState extends State<HokmPage>{
 final rng=math.Random();final suits=['♠','♥','♦','♣'];final ranks=['۲','۳','۴','۵','۶','۷','۸','۹','۱۰','سرباز','بی‌بی','شاه','آس'];List<String> hand=[];String trump='';String msg='کارت‌ها را بگیر و خال حکم را انتخاب کن.';
 void deal(){final deck=[for(final s in suits)for(final r in ranks]'$r$s']..shuffle(rng);setState(()=>{hand=deck.take(13).toList(),trump='',msg='حکم را انتخاب کن.'});}
 @override void initState(){super.initState();deal();}
 @override Widget build(BuildContext c)=>_page('حکم چهارنفره',Column(children:[
 Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF173D35),Color(0xFF0B211F)]),borderRadius:BorderRadius.circular(23),border:Border.all(color:gold.withValues(alpha:.3)),boxShadow:[const BoxShadow(color:Colors.black54,blurRadius:16,offset:Offset(0,8))]),child:Column(children:[const Text('ROYAL TABLE',style:TextStyle(color:gold,letterSpacing:2,fontWeight:FontWeight.w900)),const SizedBox(height:14),const Row(mainAxisAlignment:MainAxisAlignment.spaceAround,children:[Text('حریف',style:TextStyle(color:Colors.white70)),Text('یار',style:TextStyle(color:cyan)),Text('حریف',style:TextStyle(color:Colors.white70))]),const SizedBox(height:14),Text('حکم: '+(trump.isEmpty?'—':trump),style:const TextStyle(fontSize:24,color:gold,fontWeight:FontWeight.w900)),Text(msg,style:const TextStyle(color:Colors.white70))])),
 const SizedBox(height:14),if(trump.isEmpty)Wrap(spacing:10,children:suits.map((s)=>ActionChip(label:Text(s,style:TextStyle(fontSize:25,color:s=='♥'||s=='♦'?Colors.redAccent:Colors.white)),onPressed:()=>setState(()=>{trump=s,msg='حکم انتخاب شد؛ کارت‌ها را لمس کن.'})).toList()),
 const SizedBox(height:12),Wrap(spacing:6,runSpacing:8,alignment:WrapAlignment.center,children:hand.map((card)=>InkWell(onTap:()=>setState(()=>{hand.remove(card),msg='کارت از دست تو خارج شد.'}),child:Container(width:68,height:92,decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(11),border:Border.all(color:gold.withValues(alpha:.5)),boxShadow:[const BoxShadow(color:Colors.black45,blurRadius:7,offset:Offset(0,4))]),child:Center(child:Text(card,style:TextStyle(fontSize:14,fontWeight:FontWeight.w900,color:card.contains('♥')||card.contains('♦')?Colors.redAccent:Colors.black))))).toList()),
 TextButton(onPressed:deal,child:const Text('دست جدید'))
 ]));
}}
