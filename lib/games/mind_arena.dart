import 'package:flutter/material.dart';
const _mindPanel = Color(0xFF1A1416);
class _MindQuestion {
  const _MindQuestion(this.prompt, this.options, this.answer, this.explanation);
  final String prompt; final List<String> options; final int answer; final String explanation;
}
const _mindQuestions = <_MindQuestion>[
  _MindQuestion('دنباله را کامل کن: ۲، ۶، ۱۲، ۲۰، ۳۰، ؟', ['۳۶','۴۰','۴۲','۴۸'], 2, 'اختلاف‌ها ۴، ۶، ۸ و ۱۰ هستند؛ اختلاف بعدی ۱۲ است، پس پاسخ ۴۲ می‌شود.'),
  _MindQuestion('کدام عدد با بقیه متفاوت است؟', ['۱۱','۱۳','۱۵','۱۷'], 2, '۱۱، ۱۳ و ۱۷ عدد اول‌اند؛ ۱۵ بر ۳ و ۵ بخش‌پذیر است.'),
  _MindQuestion('اگر همهٔ لاله‌ها گل باشند و هیچ گلی فلز نباشد، کدام نتیجه قطعی است؟', ['همهٔ لاله‌ها فلزند','هیچ لاله‌ای فلز نیست','بعضی فلزها لاله‌اند','نمی‌توان نتیجه گرفت'], 1, 'لاله‌ها زیرمجموعهٔ گل‌ها هستند و گل‌ها فلز نیستند؛ پس لاله‌ها نیز فلز نیستند.'),
  _MindQuestion('کدام مورد با سه مورد دیگر هم‌گروه نیست؟', ['مربع','مثلث','دایره','مکعب'], 3, 'مکعب یک جسم سه‌بعدی است؛ سه گزینهٔ دیگر شکل دوبعدی‌اند.'),
  _MindQuestion('اگر امروز دوشنبه باشد، ۱۷ روز دیگر چه روزی است؟', ['سه‌شنبه','چهارشنبه','پنجشنبه','جمعه'], 2, '۱۷ روز برابر با دو هفته و سه روز است؛ دوشنبه به‌علاوهٔ سه روز می‌شود پنجشنبه.'),
  _MindQuestion('در جعبه ۴ توپ قرمز و ۴ توپ آبی است. حداقل چند توپ برداری تا حتماً دو توپ هم‌رنگ داشته باشی؟', ['۲','۳','۴','۵'], 1, 'با دو توپ ممکن است یکی از هر رنگ باشد؛ توپ سوم حتماً با یکی از آن دو هم‌رنگ است.'),
  _MindQuestion('کتاب به خواندن، همان‌طور که چنگال به ...', ['نوشتن','خوردن','نقاشی','اندازه‌گیری'], 1, 'کاربرد معمول کتاب خواندن و کاربرد معمول چنگال خوردن است.'),
  _MindQuestion('یک ساعت ۱۵ دقیقه جلوتر از ساعت ۱۰:۰۰ است. زمان واقعی چیست؟', ['۹:۳۰','۹:۴۵','۱۰:۱۵','۱۰:۳۰'], 1, 'اگر ساعت ۱۵ دقیقه جلو باشد، از زمان نمایش‌داده‌شده ۱۵ دقیقه کم می‌کنیم: ۹:۴۵.'),
];
class MindRoomPage extends StatelessWidget {
  const MindRoomPage({super.key, required this.onScore}); final void Function(int) onScore;
  @override Widget build(BuildContext context) => _QuizExperience(title:'اتاق ذهن', subtitle:'با آرامش فکر کن؛ پس از هر پاسخ، دلیل جواب را ببین.', opponentMode:false, onScore:onScore);
}
class BrainArenaPage extends StatelessWidget {
  const BrainArenaPage({super.key, required this.onScore}); final void Function(int) onScore;
  @override Widget build(BuildContext context) => _QuizExperience(title:'نبرد نخبگان', subtitle:'رقابت تمرینی محلی؛ امتیاز خودت را با حریف رایانه‌ای مقایسه کن.', opponentMode:true, onScore:onScore);
}
class _QuizExperience extends StatefulWidget {
  const _QuizExperience({required this.title, required this.subtitle, required this.opponentMode, required this.onScore});
  final String title, subtitle; final bool opponentMode; final void Function(int) onScore;
  @override State<_QuizExperience> createState()=>_QuizExperienceState();
}
class _QuizExperienceState extends State<_QuizExperience> {
  int _index=0, _score=0, _opponentScore=0; int? _selected; bool _finished=false, _saved=false;
  _MindQuestion get _question=>_mindQuestions[_index];
  void _answer(int choice) {
    if (_selected!=null || _finished) return;
    setState(() { _selected=choice; if(choice==_question.answer) _score+=10; if(widget.opponentMode && _index%3!=1) _opponentScore+=10; });
  }
  void _next() {
    if(_selected==null) return;
    if(_index==_mindQuestions.length-1) { setState(()=>_finished=true); if(!_saved){_saved=true;widget.onScore(_score);} }
    else { setState((){_index++;_selected=null;}); }
  }
  void _restart()=>setState((){_index=0;_score=0;_opponentScore=0;_selected=null;_finished=false;_saved=false;});
  @override Widget build(BuildContext context) {
    final total=_mindQuestions.length*10;
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xFF101012), accent.withValues(alpha: 0.10), const Color(0xFF101012)],
        ),
      ),
      child: ListView(padding:const EdgeInsets.all(16),children:[
      Text(widget.title,style:TextStyle(color:accent,fontSize:24,fontWeight:FontWeight.w900)),
      const SizedBox(height:6),Text(widget.subtitle,style:const TextStyle(color:Colors.white70,height:1.6)),
      const SizedBox(height:18),
      if(!_finished)...[
        LinearProgressIndicator(value:(_index+1)/_mindQuestions.length,color:accent,backgroundColor:Colors.white12),
        const SizedBox(height:12),
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
          Text('پرسش ${_index+1} از ${_mindQuestions.length}',style:const TextStyle(color:Colors.white70)),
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
        const SizedBox(height:14),SizedBox(width:double.infinity,child:FilledButton(onPressed:_selected==null?null:_next,child:Text(_index==_mindQuestions.length-1?'نمایش نتیجه':'پرسش بعدی'))),
      ] else ...[
        Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:_mindPanel,borderRadius:BorderRadius.circular(20),border:Border.all(color:accent.withValues(alpha:.4))),child:Column(children:[
          Icon(widget.opponentMode?Icons.emoji_events:Icons.psychology_alt,color:accent,size:54),const SizedBox(height:12),
          Text(widget.opponentMode?(_score>=_opponentScore?'این دور را بردی!':'حریف این دور جلو افتاد'):'تمرین به پایان رسید',style:TextStyle(fontSize:21,fontWeight:FontWeight.w900,color:accent)),
          const SizedBox(height:12),Text('امتیاز تو: $_score از $total',style:const TextStyle(fontSize:17)),
          if(widget.opponentMode)Text('امتیاز حریف تمرینی: $_opponentScore',style:const TextStyle(color:Colors.lightBlueAccent)),
          const SizedBox(height:8),Text('پاسخ درست: ${_score~/10} از ${_mindQuestions.length}',style:const TextStyle(color:Colors.white70)),
        ])),
        const SizedBox(height:16),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_restart,icon:const Icon(Icons.refresh),label:const Text('شروع دوباره'))),
      ],
    ]));
  }
}
