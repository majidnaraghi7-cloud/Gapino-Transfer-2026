import 'dart:math';
import 'package:flutter/material.dart';
const _mindPanel = Color(0xCC1A1416);
class _MindQuestion {
  const _MindQuestion(this.prompt, this.options, this.answer, this.explanation, {this.stage = 1});
  final String prompt; final List<String> options; final int answer; final String explanation; final int stage;
}
const _mindQuestions = <_MindQuestion>[
  _MindQuestion('دنباله را کامل کن: ۲، ۶، ۱۲، ۲۰، ۳۰، ؟', ['۳۶','۴۰','۴۲','۴۸'], 2, 'اختلاف‌ها ۴، ۶، ۸ و ۱۰ هستند؛ اختلاف بعدی ۱۲ است، پس پاسخ ۴۲ می‌شود.', stage: 1),
  _MindQuestion('کدام عدد با بقیه متفاوت است؟', ['۱۱','۱۳','۱۵','۱۷'], 2, '۱۱، ۱۳ و ۱۷ عدد اول‌اند؛ ۱۵ بر ۳ و ۵ بخش‌پذیر است.', stage: 1),
  _MindQuestion('اگر همهٔ لاله‌ها گل باشند و هیچ گلی فلز نباشد، کدام نتیجه قطعی است؟', ['همهٔ لاله‌ها فلزند','هیچ لاله‌ای فلز نیست','بعضی فلزها لاله‌اند','نمی‌توان نتیجه گرفت'], 1, 'لاله‌ها زیرمجموعهٔ گل‌ها هستند و گل‌ها فلز نیستند؛ پس لاله‌ها نیز فلز نیستند.', stage: 1),
  _MindQuestion('کدام مورد با سه مورد دیگر هم‌گروه نیست؟', ['مربع','مثلث','دایره','مکعب'], 3, 'مکعب یک جسم سه‌بعدی است؛ سه گزینهٔ دیگر شکل دوبعدی‌اند.', stage: 1),
  _MindQuestion('اگر امروز دوشنبه باشد، ۱۷ روز دیگر چه روزی است؟', ['سه‌شنبه','چهارشنبه','پنجشنبه','جمعه'], 2, '۱۷ روز برابر با دو هفته و سه روز است؛ دوشنبه به‌علاوهٔ سه روز می‌شود پنجشنبه.', stage: 2),
  _MindQuestion('در جعبه ۴ توپ قرمز و ۴ توپ آبی است. حداقل چند توپ برداری تا حتماً دو توپ هم‌رنگ داشته باشی؟', ['۲','۳','۴','۵'], 1, 'با دو توپ ممکن است یکی از هر رنگ باشد؛ توپ سوم حتماً با یکی از آن دو هم‌رنگ است.', stage: 2),
  _MindQuestion('کتاب به خواندن، همان‌طور که چنگال به ...', ['نوشتن','خوردن','نقاشی','اندازه‌گیری'], 1, 'کاربرد معمول کتاب خواندن و کاربرد معمول چنگال خوردن است.', stage: 2),
  _MindQuestion('یک ساعت ۱۵ دقیقه جلوتر از ساعت ۱۰:۰۰ است. زمان واقعی چیست؟', ['۹:۳۰','۹:۴۵','۱۰:۱۵','۱۰:۳۰'], 1, 'اگر ساعت ۱۵ دقیقه جلو باشد، از زمان نمایش‌داده‌شده ۱۵ دقیقه کم می‌کنیم: ۹:۴۵.', stage: 2),
  _MindQuestion('اگر ۴ کارگر با سرعت یکسان کاری را در ۶ ساعت انجام دهند، ۸ کارگر همان کار را در چند ساعت انجام می‌دهند؟', ['۲ ساعت','۳ ساعت','۴ ساعت','۱۲ ساعت'], 1, 'با دو برابر شدن تعداد کارگران، زمان لازم نصف می‌شود؛ ۶ تقسیم بر ۲ برابر با ۳ ساعت است.', stage: 3),
  _MindQuestion('دنبالهٔ ۱، ۸، ۲۷، ۶۴، ۱۲۵، ؟ را کامل کن.', ['۱۸۰','۱۹۶','۲۱۶','۲۲۵'], 2, 'این اعداد مکعب اعداد طبیعی ۱ تا ۵ هستند؛ عدد بعدی ۶ به توان ۳، یعنی ۲۱۶ است.', stage: 3),
  _MindQuestion('در یک مسابقه، سارا جلوتر از مینا و مینا جلوتر از ندا قرار دارد. چه کسی نفر اول است؟', ['سارا','مینا','ندا','اطلاعات کافی نیست'], 0, 'ترتیب داده‌شده سارا، سپس مینا و بعد نداست؛ بنابراین سارا جلوتر از هر دو است.', stage: 3),
  _MindQuestion('مستطیلی با طول ۹ و عرض ۶ واحد، چه محیطی دارد؟', ['۱۵','۳۰','۴۸','۵۴'], 1, 'محیط مستطیل دو برابر مجموع طول و عرض است: ۲ × (۹ + ۶) = ۳۰ واحد.', stage: 3),
  _MindQuestion('در کیسه‌ای ۳ مهرهٔ قرمز و ۲ مهرهٔ آبی وجود دارد. احتمال انتخاب مهرهٔ آبی در یک برداشت تصادفی چقدر است؟', ['۱/۵','۲/۵','۳/۵','۲/۳'], 1, 'دو مهره از مجموع پنج مهره آبی‌اند؛ احتمال برابر با ۲/۵ است.', stage: 4),
  _MindQuestion('همهٔ پرندگان بال دارند و پنگوئن یک پرنده است. کدام نتیجه از این دو گزاره به‌طور منطقی به دست می‌آید؟', ['پنگوئن بال دارد','پنگوئن پرواز می‌کند','همهٔ پرندگان پرواز می‌کنند','پنگوئن پستاندار است'], 0, 'چون پنگوئن در گروه پرندگان قرار دارد و همهٔ پرندگانِ گزاره بال دارند، پنگوئن نیز بال دارد؛ پرواز کردن نتیجه نمی‌شود.', stage: 4),
  _MindQuestion('چهار نفر هر کدام فقط یک‌بار با هر یک از سه نفر دیگر دست می‌دهند. در مجموع چند دست‌دادن رخ می‌دهد؟', ['۴','۵','۶','۸'], 2, 'هر دست‌دادن یک جفت متفاوت می‌سازد؛ تعداد جفت‌های چهار نفر برابر ۴×۳÷۲، یعنی ۶ است.', stage: 4),
  _MindQuestion('کدام عدد با سه عدد دیگر هم‌الگو نیست؟', ['۸','۲۷','۶۴','۱۰۰'], 3, '۸، ۲۷ و ۶۴ به‌ترتیب مکعب ۲، ۳ و ۴ هستند؛ ۱۰۰ مکعب یک عدد صحیح نیست.', stage: 4),
  _MindQuestion('در یک رمزگذاری، هر حرف انگلیسی با حرف بعدی الفبا جایگزین می‌شود؛ اگر CAT به DBU تبدیل شود، DOG به چه تبدیل می‌شود؟', ['EPH','EOG','DPH','FQI'], 0, 'هر حرف یک جایگاه جلو می‌رود: D به E، O به P و G به H؛ پس حاصل EPH است.', stage: 5),
  _MindQuestion('در ساعت دقیقاً ۳:۰۰، زاویهٔ کوچک‌تر میان عقربهٔ ساعت‌شمار و دقیقه‌شمار چند درجه است؟', ['۴۵','۶۰','۹۰','۱۸۰'], 2, 'دقیقه‌شمار روی ۱۲ و ساعت‌شمار روی ۳ است؛ فاصلهٔ آن‌ها یک‌چهارم دایره، یعنی ۹۰ درجه است.', stage: 5),
  _MindQuestion('اگر قیمت ۵ دفتر برابر ۲۰۰ هزار تومان باشد و قیمت هر دفتر یکسان باشد، قیمت ۳ دفتر چقدر است؟', ['۸۰ هزار','۱۰۰ هزار','۱۲۰ هزار','۱۵۰ هزار'], 2, 'قیمت هر دفتر ۴۰ هزار تومان است؛ سه دفتر ۱۲۰ هزار تومان می‌شود.', stage: 5),
  _MindQuestion('در یک تاس استاندارد، مجموع شماره‌های دو وجه روبه‌رو ۷ است. وجه روبه‌روی عدد ۲ کدام است؟', ['۳','۴','۵','۶'], 2, 'در تاس استاندارد، دو وجه مقابل مکمل ۷ هستند؛ ۷ منهای ۲ برابر ۵ است.', stage: 5),
];
class MindRoomPage extends StatelessWidget {
  const MindRoomPage({super.key, required this.onScore, required this.stage}); final void Function(int) onScore; final int stage;
  @override Widget build(BuildContext context) => _QuizExperience(title:'اتاق ذهن', subtitle:'چالش‌های مرحله‌ای منطق و استدلال؛ پس از هر پاسخ، دلیل جواب را ببین.', opponentMode:false, onScore:onScore, stage:stage);
}
class BrainArenaPage extends StatelessWidget {
  const BrainArenaPage({super.key, required this.onScore, required this.stage}); final void Function(int) onScore; final int stage;
  @override Widget build(BuildContext context) => _QuizExperience(title:'نبرد نخبگان', subtitle:'رقابت تمرینی مرحله‌ای و محلی؛ امتیاز خودت را با حریف رایانه‌ای مقایسه کن.', opponentMode:true, onScore:onScore, stage:stage);
}
class _QuizExperience extends StatefulWidget {
  const _QuizExperience({required this.title, required this.subtitle, required this.opponentMode, required this.onScore, required this.stage});
  final String title, subtitle; final bool opponentMode; final void Function(int) onScore; final int stage;
  @override State<_QuizExperience> createState()=>_QuizExperienceState();
}
class _QuizExperienceState extends State<_QuizExperience> {
  int _index=0, _score=0, _opponentScore=0;
  int? _selected;
  bool _finished=false, _saved=false;
  late List<_MindQuestion> _roundQuestions;

  @override
  void initState() {
    super.initState();
    _roundQuestions = _questionsForStage(widget.stage)..shuffle(Random());
  }

  static const _stageNames = ['تازه‌وارد', 'آغازگر', 'پیگیر', 'ماهر', 'استاد'];
  static const _stageDescriptions = [
    'گرم‌کردن ذهن: تشخیص الگوها و دسته‌بندی ساده.',
    'گام دوم: دنباله‌ها، زمان و توجه به جزئیات.',
    'گام سوم: محاسبه و استدلال چندمرحله‌ای.',
    'گام چهارم: احتمال، منطق و رابطه‌های دقیق.',
    'مرحلهٔ استاد: رمزگذاری و استنتاج پیشرفته‌تر.',
  ];
  List<_MindQuestion> _questionsForStage(int value) => _mindQuestions.where((q) => q.stage == value).toList();
  _MindQuestion get _question => _roundQuestions[_index];
  void _answer(int choice) {
    if (_selected!=null || _finished) return;
    setState(() { _selected=choice; if(choice==_question.answer) _score+=10; if(widget.opponentMode && Random().nextInt(100)<68) _opponentScore+=10; });
  }
  void _next() {
    if(_selected==null) return;
    if(_index==_roundQuestions.length-1) { setState(()=>_finished=true); if(!_saved){_saved=true;widget.onScore(_score);} }
    else { setState((){_index++;_selected=null;}); }
  }
  void _restart() {
    final previousOpening = _roundQuestions.first;
    final nextRound = _questionsForStage(widget.stage)..shuffle(Random());
    if (nextRound.length > 1 && identical(nextRound.first, previousOpening)) {
      nextRound[0] = nextRound[1];
      nextRound[1] = previousOpening;
    }
    setState(() {
      _roundQuestions = nextRound;
      _index = 0;
      _score = 0;
      _opponentScore = 0;
      _selected = null;
      _finished = false;
      _saved = false;
    });
  }
  @override Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final total=_roundQuestions.length*10;
    return Container(color:Colors.transparent,child:ListView(padding:const EdgeInsets.all(16),children:[
      Text(widget.title,style:TextStyle(color:accent,fontSize:24,fontWeight:FontWeight.w900)),
      const SizedBox(height:5),
      Text('مرحله ${widget.stage}: ${_stageNames[widget.stage-1]}',style:TextStyle(color:accent,fontWeight:FontWeight.bold)),
      const SizedBox(height:5),Text(_stageDescriptions[widget.stage-1],style:const TextStyle(color:Colors.white70,height:1.6)),
      const SizedBox(height:4),Text(widget.subtitle,style:const TextStyle(color:Colors.white54,height:1.5,fontSize:12)),
      const SizedBox(height:18),
      if(!_finished)...[
        LinearProgressIndicator(value:(_index+1)/_roundQuestions.length,color:accent,backgroundColor:Colors.white12),
        const SizedBox(height:12),
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
          Text('پرسش ${_index+1} از ${_roundQuestions.length}',style:const TextStyle(color:Colors.white70)),
          Text('امتیاز: $_score',style:TextStyle(color:accent,fontWeight:FontWeight.bold)),
        ]),
        if(widget.opponentMode)...[const SizedBox(height:6),Text('حریف تمرینی رایانه‌ای: $_opponentScore',style:const TextStyle(color:Colors.lightBlueAccent))],
        const SizedBox(height:18),
        Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:_mindPanel,borderRadius:BorderRadius.circular(18),border:Border.all(color:accent.withValues(alpha:.35))),child:Text(_question.prompt,style:const TextStyle(fontSize:19,fontWeight:FontWeight.w700,height:1.6))),
        const SizedBox(height:14),
        ...List.generate(_question.options.length,(i){
          final chosen=_selected==i, correct=_question.answer==i; Color border=Colors.white24;
          if(_selected!=null&&correct) border=Colors.greenAccent; if(chosen&&!correct) border=Colors.redAccent;
          return Padding(padding:const EdgeInsets.only(bottom:9),child:OutlinedButton(
            style:OutlinedButton.styleFrom(alignment:Alignment.centerRight,padding:const EdgeInsets.symmetric(horizontal:14,vertical:15),side:BorderSide(color:border,width:1.4),backgroundColor:chosen?Colors.white10:Colors.transparent),
            onPressed:_selected==null?()=>_answer(i):null,
            child:Row(children:[Expanded(child:Text(_question.options[i],style:const TextStyle(fontSize:16))),if(_selected!=null&&correct)const Icon(Icons.check_circle,color:Colors.greenAccent),if(chosen&&!correct)const Icon(Icons.cancel,color:Colors.redAccent)]),
          ));
        }),
        if(_selected!=null)Container(margin:const EdgeInsets.only(top:6),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:Colors.white.withValues(alpha:.06),borderRadius:BorderRadius.circular(12)),child:Text(_question.explanation,style:const TextStyle(color:Colors.white70,height:1.6))),
        const SizedBox(height:14),SizedBox(width:double.infinity,child:FilledButton(onPressed:_selected==null?null:_next,child:Text(_index==_roundQuestions.length-1?'نمایش نتیجه':'پرسش بعدی'))),
      ] else ...[
        Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:_mindPanel,borderRadius:BorderRadius.circular(20),border:Border.all(color:accent.withValues(alpha:.4))),child:Column(children:[
          Icon(widget.opponentMode?Icons.emoji_events:Icons.psychology_alt,color:accent,size:54),const SizedBox(height:12),
          Text(widget.opponentMode?(_score>=_opponentScore?'این دور را بردی!':'حریف این دور جلو افتاد'):'تمرین به پایان رسید',style:TextStyle(fontSize:21,fontWeight:FontWeight.w900,color:accent)),
          const SizedBox(height:12),Text('امتیاز تو: $_score از $total',style:const TextStyle(fontSize:17)),
          if(widget.opponentMode)Text('امتیاز حریف تمرینی: $_opponentScore',style:const TextStyle(color:Colors.lightBlueAccent)),
          const SizedBox(height:8),Text('پاسخ درست: ${_score~/10} از ${_roundQuestions.length}',style:const TextStyle(color:Colors.white70)),
        ])),
        const SizedBox(height:16),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_restart,icon:const Icon(Icons.refresh),label:const Text('شروع دوباره'))),
      ],
    ]));
  }
}
