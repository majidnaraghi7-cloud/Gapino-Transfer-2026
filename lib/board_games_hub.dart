import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'games/speed_race.dart';
import 'games/mystery_case.dart';
import 'games/ludo_3d_preview.dart';

const ink = Color(0xFF080A13);
const gold = Color(0xFFFFD27A);
const cyan = Color(0xFF62D8E8);
const violet = Color(0xFF8C6BFF);

class BoardGamesHubPage extends StatelessWidget {
  const BoardGamesHubPage({super.key, this.onScore});
  final ValueChanged<int>? onScore;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ink,
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('GAPINO • BOARD CLUB', style: TextStyle(color: cyan, letterSpacing: 2, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const Text('باشگاه بازی‌های رومیزی', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900, color: gold)),
          const SizedBox(height: 16),
          Container(
            height: 160,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(25),
              gradient: const LinearGradient(colors: [Color(0xFF45326E), Color(0xFF131C32)]),
              border: Border.all(color: gold.withValues(alpha: .4)),
              boxShadow: [BoxShadow(color: violet.withValues(alpha: .25), blurRadius: 28, offset: const Offset(0, 12))],
            ),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('THE GRAND TABLE', style: TextStyle(color: gold, letterSpacing: 2, fontWeight: FontWeight.w900)),
              SizedBox(height: 8),
              Text('رقابت، تمرکز، هیجان', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              Text('سه بازی کلاسیک با عمق بصری و نورپردازی', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white70, fontSize: 10)),
            ]),
          ),
          const SizedBox(height: 20),
          _BoardCard('منچ سلطنتی', 'ROYAL LUDO', 'تاس بینداز و مهره‌ها را به خانه برسان.', Icons.casino_rounded, const Color(0xFFFF657A),
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LudoPage()))),
          _BoardCard('شطرنج کلاسیک', 'GRAND CHESS', 'صفحه تمرینی دونفره با مهره‌های برجسته.', Icons.grid_4x4_rounded, cyan,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChessPage()))),
          _BoardCard('حکم چهارنفره', 'ROYAL HOKM', 'کارت‌ها را پخش کن و خال حکم را انتخاب کن.', Icons.style_rounded, gold,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HokmPage()))),
          _BoardCard('مسابقه سرعت', 'SPEED RACE', 'رقابت پرهیجان در مسیرهای مسابقه.', Icons.speed_rounded, const Color(0xFFFFA64D),
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => HighwayRacingPage(onScore: onScore ?? (_) {}, stage: 1)))),
          _BoardCard('پرونده مرموز', 'MYSTERY CASE', 'سرنخ‌ها را کنار هم بگذار و راز را کشف کن.', Icons.manage_search_rounded, const Color(0xFFB18CFF),
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => MysteryCasePage(onScore: onScore ?? (_) {})))),
        ],
      ),
    ),
  );
}

class _BoardCard extends StatelessWidget {
  const _BoardCard(this.title, this.english, this.description, this.icon, this.accent, this.onTap);
  final String title, english, description;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 17),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(27),
        child: Ink(
          height: 166,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(27),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [accent.withValues(alpha: .32), const Color(0xFF24243A), const Color(0xFF0D101D)]),
            border: Border.all(color: accent.withValues(alpha: .52), width: 1.15),
            boxShadow: [
              BoxShadow(color: accent.withValues(alpha: .20), blurRadius: 28, offset: const Offset(0, 12)),
              const BoxShadow(color: Colors.black87, blurRadius: 12, offset: Offset(0, 8)),
            ],
          ),
          child: Stack(children: [
            Positioned(right: -12, top: -28, child: Container(
              width: 150, height: 150,
              decoration: BoxDecoration(shape: BoxShape.circle,
                gradient: RadialGradient(colors: [accent.withValues(alpha: .24), accent.withValues(alpha: 0)])),
            )),
            Positioned(right: 12, top: 12, child: Transform.rotate(
              angle: -.12,
              child: Container(width: 78, height: 78,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(19),
                  gradient: LinearGradient(begin: Alignment.topLeft,end: Alignment.bottomRight,
                    colors: [accent.withValues(alpha: .42), const Color(0xFF111421)]),
                  border: Border.all(color: accent.withValues(alpha: .6)),
                  boxShadow: [BoxShadow(color: accent.withValues(alpha: .25),blurRadius: 16,offset: const Offset(0,7))],
                ),
                child: Icon(icon,size:43,color:accent),
              ),
            )),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width:7,height:7,decoration:BoxDecoration(color:accent,shape:BoxShape.circle,boxShadow:[BoxShadow(color:accent,blurRadius:8)])),
                const SizedBox(width:9),
                Text(english,style:TextStyle(color:accent,fontSize:9,letterSpacing:2,fontWeight:FontWeight.w900)),
                const Spacer(),
                Icon(Icons.arrow_outward_rounded,color:accent,size:19),
              ]),
              const Spacer(),
              Text(title,style:const TextStyle(fontSize:21,fontWeight:FontWeight.w900,color:Colors.white)),
              const SizedBox(height:4),
              SizedBox(width:MediaQuery.sizeOf(context).width*.60,
                child:Text(description,maxLines:1,overflow:TextOverflow.ellipsis,
                  style:const TextStyle(color:Colors.white70,fontSize:11))),
              const SizedBox(height:7),
              Row(children:[
                Text('ورود به میز بازی',style:TextStyle(color:accent,fontSize:10,fontWeight:FontWeight.w800)),
                const SizedBox(width:5),Icon(Icons.chevron_left,color:accent,size:15),
              ]),
            ]),
          ]),
        ),
      ),
    ),
  );
}

Widget _gamePage(String title, Widget child) => Scaffold(
  backgroundColor: ink,
  appBar: AppBar(
    elevation:0,
    backgroundColor:ink,
    foregroundColor:gold,
    title:Text(title,style:const TextStyle(color:gold,fontWeight:FontWeight.w900,letterSpacing:.2)),
    flexibleSpace:Container(decoration:const BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Color(0xFF272039),ink]))),
    bottom:PreferredSize(preferredSize:const Size.fromHeight(1),child:Container(height:1,color:gold.withValues(alpha:.28))),
  ),
  body: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: child)),
);

class _LudoBoardPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect=Offset.zero & size;
    final r=RRect.fromRectAndRadius(rect.deflate(3),const Radius.circular(22));
    final bg=Paint()..shader=const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFF70502D),Color(0xFF261B1B),Color(0xFF0C111C)]).createShader(rect);
    canvas.drawRRect(r,bg);
    canvas.drawRRect(r,Paint()..style=PaintingStyle.stroke..strokeWidth=2..color=gold);
    final cell=size.width/11;
    final track=Paint()..color=const Color(0xFFBDA77C).withValues(alpha:.18);
    for(var row=0;row<11;row++){for(var col=0;col<11;col++){
      final home=(row<4&&col<4)||(row<4&&col>6)||(row>6&&col<4)||(row>6&&col>6);
      final center=(row>=4&&row<=6&&col>=4&&col<=6);
      if(!home&&!center&&(row==4||row==5||row==6||col==4||col==5||col==6)){
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(col*cell+2,row*cell+2,cell-4,cell-4),const Radius.circular(4)),track);
      }
    }}
    void base(int row,int col,Color color){
      final br=RRect.fromRectAndRadius(Rect.fromLTWH(col*cell+5,row*cell+5,cell*4-10,cell*4-10),const Radius.circular(17));
      canvas.drawRRect(br,Paint()..color=color.withValues(alpha:.26));
      canvas.drawRRect(br,Paint()..style=PaintingStyle.stroke..strokeWidth=1.5..color=color.withValues(alpha:.8));
    }
    base(0,0,const Color(0xFFFF5B73));base(0,7,const Color(0xFF62D8E8));
    base(7,0,const Color(0xFFFFC857));base(7,7,const Color(0xFF8C6BFF));
    final center=Offset(size.width/2,size.height/2);
    final path=Path()..moveTo(center.dx,center.dy-cell*1.45)..lineTo(center.dx+cell*1.45,center.dy)..lineTo(center.dx,center.dy+cell*1.45)..lineTo(center.dx-cell*1.45,center.dy)..close();
    canvas.drawPath(path,Paint()..shader=const LinearGradient(colors:[Color(0xFFFFE6A6),Color(0xFF9C6A2B)]).createShader(rect));
    canvas.drawPath(path,Paint()..style=PaintingStyle.stroke..strokeWidth=2..color=const Color(0xFFFFF0C7));
    canvas.drawCircle(center,cell*.55,Paint()..color=const Color(0xFF171522));
    final star=TextPainter(text:const TextSpan(text:'✦',style:TextStyle(color:Color(0xFFFFD27A),fontSize:25)),textDirection:TextDirection.ltr)..layout();
    star.paint(canvas,center-Offset(star.width/2,star.height/2));
  }
  @override bool shouldRepaint(covariant CustomPainter oldDelegate)=>false;
}

class LudoPage extends StatefulWidget {
  const LudoPage({super.key});
  @override State<LudoPage> createState() => _LudoPageState();
}
class _LudoPageState extends State<LudoPage> {
  final _random = math.Random();
  final _red = [-1, -1, -1, -1];
  final _blue = [-1, -1, -1, -1];
  int _turn = 0;
  int _dice = 0;
  String _message = 'نوبت قرمز؛ تاس را پرتاب کن.';
  List<int> get _active => _turn == 0 ? _red : _blue;

  void _roll() {
    if (_dice != 0) return;
    setState(() {
      _dice = _random.nextInt(6) + 1;
      _message = 'مهره‌ای را انتخاب کن.';
    });
  }

  void _move(int index) {
    if (_dice == 0) return;
    final position = _active[index];
    if (position < 0 && _dice != 6) return;
    if (position >= 0 && position + _dice > 57) return;
    setState(() {
      _active[index] = position < 0 ? 0 : position + _dice;
      _dice = 0;
      _turn = 1 - _turn;
      _message = _turn == 0 ? 'نوبت قرمز' : 'نوبت آبی';
    });
  }

  void _restart() {
    setState(() {
      _red.fillRange(0, 4, -1);
      _blue.fillRange(0, 4, -1);
      _turn = 0;
      _dice = 0;
      _message = 'بازی از نو آغاز شد.';
    });
  }

  @override
  Widget build(BuildContext context) => _gamePage('منچ سلطنتی', Column(children: [
    const Text('منچ دونفره محلی • برای ورود به مسیر عدد ۶ لازم است.', style: TextStyle(color: Colors.white60)),
    const SizedBox(height: 10),
    OutlinedButton.icon(
      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Ludo3DPreviewPage())),
      icon: const Icon(Icons.view_in_ar_rounded),
      label: const Text('آزمایش میز سه‌بعدی واقعی'),
      style: OutlinedButton.styleFrom(foregroundColor: gold, side: BorderSide(color: gold.withValues(alpha: .55))),
    ),
    const SizedBox(height: 18),
    Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: const Color(0xFF171B2B), borderRadius: BorderRadius.circular(24), border: Border.all(color: gold.withValues(alpha: .3)), boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 18, offset: Offset(0, 9))]),
      child: Column(children: [
        const Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
          Text('ROYAL LUDO TABLE',style:TextStyle(color:gold,fontSize:10,letterSpacing:1.5,fontWeight:FontWeight.w900)),
          Icon(Icons.workspace_premium_rounded,color:gold,size:22),
        ]),
        const SizedBox(height:14),
        AspectRatio(aspectRatio:1,child:LayoutBuilder(builder:(context,box){
          final tokenSize=(box.maxWidth*.105).clamp(28.0,42.0).toDouble();
          Widget tokenGroup(List<int> positions,Color color,bool enabled){
            return Wrap(spacing:5,runSpacing:5,children:List.generate(4,(i)=>InkWell(
              onTap:enabled?()=>_move(i):null,
              borderRadius:BorderRadius.circular(50),
              child:Container(width:tokenSize,height:tokenSize,
                decoration:BoxDecoration(shape:BoxShape.circle,
                  gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color.lerp(color,Colors.white,.65)!,color,Color.lerp(color,Colors.black,.45)!]),
                  border:Border.all(color:gold.withValues(alpha:.9),width:1.4),
                  boxShadow:[BoxShadow(color:color.withValues(alpha:.55),blurRadius:9,offset:const Offset(0,4)),const BoxShadow(color:Colors.black87,blurRadius:3,offset:Offset(0,3))]),
                child:Center(child:Text(positions[i]<0?'\u0024{i+1}':'\u0024{positions[i]+1}',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:12))),
              ),
            )));
          }
          return Stack(children:[
            Positioned.fill(child:CustomPaint(painter:_LudoBoardPainter())),
            Positioned(left:box.maxWidth*.08,top:box.maxHeight*.08,width:box.maxWidth*.34,height:box.maxHeight*.34,
              child:Center(child:tokenGroup(_red,const Color(0xFFFF536C),_turn==0))),
            Positioned(right:box.maxWidth*.08,bottom:box.maxHeight*.08,width:box.maxWidth*.34,height:box.maxHeight*.34,
              child:Center(child:tokenGroup(_blue,const Color(0xFF36C6E8),_turn==1))),
          ]);
        })),
        const SizedBox(height:12),
        const SizedBox(height: 22),
        GestureDetector(
          onTap: _roll,
          child: Container(width: 86, height: 86, decoration: BoxDecoration(borderRadius: BorderRadius.circular(22),gradient: const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFFFFF0C7),Color(0xFFD5A64F),Color(0xFF80501F)]),border:Border.all(color:const Color(0xFFFFE9B1),width:2),boxShadow:[BoxShadow(color:gold.withValues(alpha:.42),blurRadius:22,offset:const Offset(0,9)),const BoxShadow(color:Colors.black87,blurRadius:8,offset:Offset(0,6))]),child: Center(child: Text(_dice == 0 ? '⚄' : _dice.toString(), style: const TextStyle(color: ink, fontSize: 42, fontWeight: FontWeight.w900)))),
        ),
        const SizedBox(height: 14),
        Text(_message, style: const TextStyle(color: gold, fontWeight: FontWeight.w900)),
        const SizedBox(height: 12),
        FilledButton(onPressed: _roll, child: const Text('پرتاب تاس')),
        TextButton(onPressed: _restart, child: const Text('شروع دوباره')),
      ]),
    ),
    const SizedBox(height: 12),
    const Text('این نسخه منچ، مسیر امتیازی ساده‌شده دارد؛ صفحه استاندارد چهار نفره و برخورد مهره‌ها هنوز تکمیل نشده‌اند.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.7)),
  ]));
}

class ChessPage extends StatefulWidget {
  const ChessPage({super.key});
  @override State<ChessPage> createState() => _ChessPageState();
}
class _ChessPageState extends State<ChessPage> {
  static const _initial = 'rnbqkbnrpppppppp................................PPPPPPPPRNBQKBNR';
  static const _symbols = {'K':'♔','Q':'♕','R':'♖','B':'♗','N':'♘','P':'♙','k':'♚','q':'♛','r':'♜','b':'♝','n':'♞'};
  late List<String> _board;
  bool _white = true;
  int? _selected;
  Set<int> _targets = {};
  String _message = 'سفید شروع می‌کند.';

  @override void initState() { super.initState(); _reset(); }
  void _reset() {
    setState(() {
      _board = _initial.split('');
      _white = true;
      _selected = null;
      _targets = {};
      _message = 'سفید شروع می‌کند.';
    });
  }
  int _side(String piece) => piece == '.' ? 0 : (piece == piece.toUpperCase() ? 1 : -1);
  bool _inside(int row, int col) => row >= 0 && row < 8 && col >= 0 && col < 8;

  Set<int> _legalTargets(int from) {
    final piece = _board[from];
    if (piece == '.' || _side(piece) != (_white ? 1 : -1)) return {};
    final row = from ~/ 8, col = from % 8, kind = piece.toLowerCase();
    final result = <int>{};
    void add(int r, int c) {
      if (!_inside(r, c)) return;
      final target = r * 8 + c;
      if (_side(_board[target]) != _side(piece)) result.add(target);
    }
    if (kind == 'p') {
      final direction = _white ? -1 : 1;
      if (_inside(row + direction, col) && _board[(row + direction) * 8 + col] == '.') {
        add(row + direction, col);
        if ((_white && row == 6) || (!_white && row == 1)) {
          if (_board[(row + direction * 2) * 8 + col] == '.') add(row + direction * 2, col);
        }
      }
      for (final dx in [-1, 1]) {
        if (_inside(row + direction, col + dx) && _side(_board[(row + direction) * 8 + col + dx]) == -_side(piece)) add(row + direction, col + dx);
      }
    } else if (kind == 'n') {
      for (final delta in [[-2,-1],[-2,1],[-1,-2],[-1,2],[1,-2],[1,2],[2,-1],[2,1]]) {
        add(row + delta[0], col + delta[1]);
      }
    } else {
      final directions = <List<int>>[];
      if (kind == 'k' || kind == 'q' || kind == 'b') directions.addAll([[-1,-1],[-1,1],[1,-1],[1,1]]);
      if (kind == 'k' || kind == 'q' || kind == 'r') directions.addAll([[-1,0],[1,0],[0,-1],[0,1]]);
      for (final delta in directions) {
        var r = row + delta[0], c = col + delta[1];
        while (_inside(r, c)) {
          final target = r * 8 + c;
          if (_side(_board[target]) == _side(piece)) break;
          result.add(target);
          if (_board[target] != '.' || kind == 'k') break;
          r += delta[0]; c += delta[1];
        }
      }
    }
    return result;
  }

  void _tapSquare(int index) {
    if (_selected == null) {
      if (_side(_board[index]) == (_white ? 1 : -1)) {
        setState(() { _selected = index; _targets = _legalTargets(index); });
      }
      return;
    }
    if (_targets.contains(index)) {
      setState(() {
        _board[index] = _board[_selected!];
        _board[_selected!] = '.';
        _selected = null;
        _targets = {};
        _white = !_white;
        _message = _white ? 'نوبت سفید' : 'نوبت سیاه';
      });
    } else {
      setState(() {
        _selected = _side(_board[index]) == (_white ? 1 : -1) ? index : null;
        _targets = _selected == null ? {} : _legalTargets(index);
      });
    }
  }

  @override
  Widget build(BuildContext context) => _gamePage('شطرنج کلاسیک', Column(children: [
    const Text('صفحه تمرینی دونفره؛ مهره و خانه مقصد را لمس کن.', style: TextStyle(color: Colors.white60)),
    const SizedBox(height: 12),
    Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors:[Color(0xFF4B3828),Color(0xFF17121A),Color(0xFF090B12)]),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color:gold.withValues(alpha:.65),width:2),
        boxShadow:[BoxShadow(color:gold.withValues(alpha:.18),blurRadius:24,offset:const Offset(0,9)),const BoxShadow(color:Colors.black87,blurRadius:18,offset:Offset(0,10))]),
      child: AspectRatio(
        aspectRatio: 1,
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 8),
          itemCount: 64,
          itemBuilder: (context, index) {
            final light = ((index ~/ 8) + index % 8).isEven;
            return GestureDetector(
              onTap: () => _tapSquare(index),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: light ? [const Color(0xFFF1DDBA), const Color(0xFFBDA17A)] : [const Color(0xFF70533F), const Color(0xFF34261F)]),
                  border: _selected == index ? Border.all(color: gold, width: 3) : (_targets.contains(index) ? Border.all(color: cyan, width: 3) : null),
                ),
                child: Center(child: _board[index] == '.' ? const SizedBox.shrink() : Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(begin: Alignment.topLeft,end: Alignment.bottomRight,
                      colors: _side(_board[index]) == 1
                        ? [const Color(0xFFFFFFFF),const Color(0xFFD9D2C4),const Color(0xFF8D877D)]
                        : [const Color(0xFF666B7B),const Color(0xFF252A38),const Color(0xFF090C14)]),
                    border: Border.all(color:_side(_board[index]) == 1 ? const Color(0xFFFFE6A6) : const Color(0xFF9AA3B7),width:1.2),
                    boxShadow:[BoxShadow(color:Colors.black.withValues(alpha:.6),blurRadius:5,offset:const Offset(1,3)),
                      BoxShadow(color:gold.withValues(alpha:.18),blurRadius:5)],
                  ),
                  child: Center(child: Text(_symbols[_board[index]] ?? '',
                    style: TextStyle(fontFamily:'serif',fontSize:27,fontWeight:FontWeight.w900,
                      color:_side(_board[index]) == 1 ? const Color(0xFF5A3D24) : const Color(0xFFF4E9D2),
                      shadows:[const Shadow(color:Colors.black54,blurRadius:3,offset:Offset(1,2))]))),
                )),
              ),
            );
          },
        ),
      ),
    ),
    const SizedBox(height: 12),
    Text(_message, style: const TextStyle(color: gold, fontWeight: FontWeight.w900)),
    const SizedBox(height: 8),
    const Text('این نسخه حرکت پایه مهره‌ها را تمرین می‌دهد؛ کیش و مات، قلعه، آن‌پاسان و ترفیع هنوز تکمیل نشده‌اند.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.7)),
    TextButton(onPressed: _reset, child: const Text('شروع دوباره')),
  ]));
}

class HokmPage extends StatefulWidget {
  const HokmPage({super.key});
  @override State<HokmPage> createState() => _HokmPageState();
}
class _HokmPageState extends State<HokmPage> {
  final _random = math.Random();
  final _suits = ['♠', '♥', '♦', '♣'];
  final _ranks = ['۲','۳','۴','۵','۶','۷','۸','۹','۱۰','سرباز','بی‌بی','شاه','آس'];
  List<String> _hand = [];
  String _trump = '';
  String _message = 'کارت‌ها را بگیر و خال حکم را انتخاب کن.';

  void _deal() {
    final deck = [for (final suit in _suits) for (final rank in _ranks) '$rank$suit']..shuffle(_random);
    setState(() {
      _hand = deck.take(13).toList();
      _trump = '';
      _message = 'حکم را انتخاب کن.';
    });
  }
  @override void initState() { super.initState(); _deal(); }

  @override
  Widget build(BuildContext context) => _gamePage('حکم چهارنفره', Column(children: [
    Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF173D35), Color(0xFF0B211F)]), borderRadius: BorderRadius.circular(23), border: Border.all(color: gold.withValues(alpha: .3)), boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 16, offset: Offset(0, 8))]),
      child: Column(children: [
        const Text('ROYAL TABLE', style: TextStyle(color: gold, letterSpacing: 2, fontWeight: FontWeight.w900)),
        const SizedBox(height: 14),
        const Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [Text('حریف', style: TextStyle(color: Colors.white70)), Text('یار', style: TextStyle(color: cyan)), Text('حریف', style: TextStyle(color: Colors.white70))]),
        const SizedBox(height: 14),
        Text('حکم: ' + (_trump.isEmpty ? '—' : _trump), style: const TextStyle(fontSize: 24, color: gold, fontWeight: FontWeight.w900)),
        Text(_message, style: const TextStyle(color: Colors.white70)),
      ]),
    ),
    const SizedBox(height: 14),
    if (_trump.isEmpty) Wrap(spacing: 10, children: _suits.map((suit) => ActionChip(
      label: Text(suit, style: TextStyle(fontSize: 25, color: suit == '♥' || suit == '♦' ? Colors.redAccent : Colors.white)),
      onPressed: () => setState(() { _trump = suit; _message = 'حکم انتخاب شد؛ کارت‌ها را لمس کن.'; }),
    )).toList()),
    const SizedBox(height: 12),
    Wrap(
      spacing: 6, runSpacing: 8, alignment: WrapAlignment.center,
      children: _hand.map((card) => InkWell(
        onTap: () => setState(() { _hand.remove(card); _message = 'کارت از دست تو خارج شد.'; }),
        child: Container(
          width: 68, height: 92,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFFFFF9E9),Color(0xFFE5D4B2),Color(0xFFB99A69)]),
            border: Border.all(color: const Color(0xFFFFE5A8), width: 1.5),
            boxShadow: [BoxShadow(color: gold.withValues(alpha:.22),blurRadius:10,offset:const Offset(0,5)),const BoxShadow(color:Colors.black54,blurRadius:4,offset:Offset(0,3))]),
          child: Stack(children:[
            Positioned(left:6,top:4,child:Text(card,style:TextStyle(fontSize:10,fontWeight:FontWeight.w900,color:card.contains('♥')||card.contains('♦')?const Color(0xFFB32142):const Color(0xFF20202A)))),
            Center(child:Text(card.substring(card.length-1),style:TextStyle(fontSize:34,fontWeight:FontWeight.w900,color:card.contains('♥')||card.contains('♦')?const Color(0xFFB32142):const Color(0xFF20202A),shadows:const[Shadow(color:Colors.white70,blurRadius:2,offset:Offset(1,1))]))),
            Positioned(right:5,bottom:3,child:Icon(Icons.auto_awesome,size:10,color:const Color(0xFF9B7437).withValues(alpha:.8))),
          ]),
        ),
      )).toList(),
    ),
    TextButton(onPressed: _deal, child: const Text('دست جدید')),
    const Text('این نسخه فعلاً میز و دست کارت را نمایش می‌دهد؛ بازی تیمی کامل، نوبت حریف‌ها و محاسبه دست‌ها در مرحله توسعه است.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.7)),
  ]));
}
