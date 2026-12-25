import 'dart:async';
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

  _MindQuestion('دنبالهٔ ۵، ۹، ۱۷، ۳۳، ؟ را کامل کن.', ['۴۹','۵۷','۶۵','۶۹'], 2, 'هر بار عدد قبلی دو برابر و سپس یک واحد کم می‌شود: ۳۳×۲−۱=۶۵.', stage: 1),
  _MindQuestion('کدام گزینه هم‌زمان هم یک عدد زوج و هم عددی اول است؟', ['۱','۲','۴','۹'], 1, 'عدد ۲ تنها عدد اول زوج است؛ هر عدد زوج بزرگ‌تر بر ۲ بخش‌پذیر است.', stage: 1),
  _MindQuestion('اگر امروز شنبه باشد، ۱۰ روز دیگر چه روزی است؟', ['دوشنبه','سه‌شنبه','چهارشنبه','پنجشنبه'], 1, '۱۰ روز برابر یک هفته و سه روز است؛ شنبه با سه روز جلو رفتن سه‌شنبه می‌شود.', stage: 2),
  _MindQuestion('سه‌چهارمِ ۲۸ چند است؟', ['۱۸','۲۰','۲۱','۲۴'], 2, 'یک‌چهارم ۲۸ برابر ۷ است؛ سه‌چهارم برابر ۲۱ می‌شود.', stage: 2),
  _MindQuestion('در یک الگو، تعداد دایره‌ها در هر ردیف ۲، ۵، ۸ و ۱۱ است. تعداد ردیف پنجم چند خواهد بود؟', ['۱۲','۱۳','۱۴','۱۵'], 2, 'در هر ردیف ۳ دایره به تعداد قبلی اضافه می‌شود؛ عدد بعدی ۱۴ است.', stage: 3),
  _MindQuestion('محیط مربعی ۳۶ سانتی‌متر است. طول هر ضلع چند سانتی‌متر است؟', ['۶','۸','۹','۱۲'], 2, 'مربع چهار ضلع برابر دارد؛ ۳۶ تقسیم بر ۴ برابر ۹ سانتی‌متر است.', stage: 3),
  _MindQuestion('در یک کیسه ۵ مهرهٔ سبز و ۵ مهرهٔ زرد است. احتمال بیرون‌آوردن مهرهٔ سبز چقدر است؟', ['۱/۵','۱/۲','۲/۵','۳/۵'], 1, 'از ۱۰ مهره، ۵ مهره سبز است؛ احتمال ۵/۱۰ یا ۱/۲ است.', stage: 4),
  _MindQuestion('اگر هیچ پژوهشگری بی‌دقت نباشد و بعضی دانشجویان پژوهشگر باشند، کدام نتیجه قطعی است؟', ['همهٔ دانشجویان دقیق‌اند','بعضی دانشجویان بی‌دقت‌اند','بعضی دانشجویان دقیق‌اند','هیچ دانشجویی پژوهشگر نیست'], 2, 'دانشجویانی که پژوهشگرند، طبق گزاره بی‌دقت نیستند؛ پس دست‌کم بعضی دانشجویان دقیق‌اند.', stage: 4),
  _MindQuestion('در رمزگذاری، هر حرف با دو حرف بعد از خودش جایگزین می‌شود. واژهٔ BAD به چه تبدیل می‌شود؟', ['CBD','DCE','DCF','DAG'], 2, 'B به D، A به C و D به F می‌رود؛ بنابراین پاسخ درست DCF است.', stage: 5),
  _MindQuestion('دو ماشین با سرعت ثابت، هر کدام در ساعت ۱۸ قطعه تولید می‌کنند. در ۲ ساعت و نیم، مجموع تولیدشان چند قطعه است؟', ['۴۵','۶۰','۸۰','۹۰'], 3, 'تولید مشترک در هر ساعت ۳۶ قطعه است؛ ۳۶×۲٫۵ برابر ۹۰ قطعه می‌شود.', stage: 5),

  _MindQuestion('دنبالهٔ مربع‌ها را کامل کن: ۱، ۴، ۹، ۱۶، ؟', ['۲۰','۲۴','۲۵','۳۶'], 2, 'این اعداد مربع ۱، ۲، ۳ و ۴ هستند؛ مربع ۵ برابر ۲۵ است.', stage: 1),
  _MindQuestion('کدام عدد در میان گزینه‌ها تنها عدد اول است؟', ['۲۱','۲۳','۲۵','۲۷'], 1, '۲۳ فقط بر ۱ و خودش بخش‌پذیر است؛ سه عدد دیگر مرکب‌اند.', stage: 1),
  _MindQuestion('اگر امروز چهارشنبه باشد، ۲۳ روز دیگر چه روزی است؟', ['سه‌شنبه','چهارشنبه','پنجشنبه','جمعه'], 3, '۲۱ روز سه هفته است؛ دو روز دیگر از چهارشنبه به جمعه می‌رسیم.', stage: 2),
  _MindQuestion('برای تهیهٔ ۴ سهم غذا ۳۰۰ گرم برنج لازم است. برای ۱۰ سهم با همان نسبت چند گرم لازم است؟', ['۶۰۰','۷۰۰','۷۵۰','۹۰۰'], 2, 'هر سهم ۷۵ گرم برنج می‌خواهد؛ ۱۰ سهم برابر ۷۵۰ گرم است.', stage: 2),
  _MindQuestion('مساحت مستطیلی ۷۲ واحد مربع و طول آن ۹ واحد است. عرض آن چند واحد است؟', ['۶','۸','۹','۱۰'], 1, 'عرض برابر مساحت تقسیم بر طول است: ۷۲ تقسیم بر ۹ برابر ۸.', stage: 3),
  _MindQuestion('چهار پمپ یکسان در ۳ ساعت، ۱۲۰ لیتر آب جابه‌جا می‌کنند. دو پمپ در همان ۳ ساعت چند لیتر جابه‌جا می‌کنند؟', ['۳۰','۴۵','۶۰','۹۰'], 2, 'دو پمپ نصف تعداد پمپ‌ها هستند؛ با زمان ثابت، مقدار کار نیز نصف و برابر ۶۰ لیتر می‌شود.', stage: 3),
  _MindQuestion('در کیسه‌ای ۳ مهرهٔ قرمز، ۲ آبی و ۵ سبز وجود دارد. احتمال انتخاب مهره‌ای غیرآبی چقدر است؟', ['۱/۵','۲/۵','۳/۵','۴/۵'], 3, '۸ مهره از مجموع ۱۰ مهره آبی نیستند؛ احتمال ۸/۱۰ یا ۴/۵ است.', stage: 4),
  _MindQuestion('همهٔ شاعران کتاب‌خوان‌اند و بعضی کتاب‌خوان‌ها آموزگارند. کدام نتیجه حتماً درست است؟', ['همهٔ شاعران آموزگارند','بعضی شاعران آموزگارند','هیچ شاعری آموزگار نیست','رابطهٔ شاعران و آموزگاران از این گزاره‌ها مشخص نمی‌شود'], 3, 'مشخص نیست افراد کتاب‌خوانِ آموزگار همان شاعران باشند؛ پس هیچ‌یک از سه رابطهٔ قطعی دیگر نتیجه نمی‌شود.', stage: 4),
  _MindQuestion('اگر هر یک از ۶ نفر فقط یک‌بار با هر نفر دیگر دست بدهد، چند دست‌دادن انجام می‌شود؟', ['۱۲','۱۵','۱۸','۳۰'], 1, 'تعداد جفت‌های متمایز برابر ۶×۵÷۲ است؛ یعنی ۱۵ دست‌دادن.', stage: 5),
  _MindQuestion('در یک رمز، هر حرف با دو حرف بعد از خودش در الفبا جایگزین می‌شود. واژهٔ MIND چه می‌شود؟', ['OKPF','OJPF','OKPE','NKPF'], 0, 'M به O، I به K، N به P و D به F تبدیل می‌شود؛ حاصل OKPF است.', stage: 5),

];

const _brainQuestions = <_MindQuestion>[
  _MindQuestion('در یک الگوی عددی، هر عدد دو برابر عدد قبلی است. پس از ۳، ۶، ۱۲ و ۲۴ چه عددی می‌آید؟', ['۳۰','۳۶','۴۸','۵۴'], 2, 'هر مرحله در ۲ ضرب می‌شود؛ ۲۴ × ۲ برابر با ۴۸ است.', stage: 1),
  _MindQuestion('کدام واژه دو حرف دارد؟', ['کتاب','آب','پنجره','مداد'], 1, 'واژهٔ آب از دو حرف الف و ب ساخته شده است.', stage: 1),
  _MindQuestion('اگر یک چراغ روشن باشد و آن را خاموش کنیم، وضعیت چراغ چیست؟', ['روشن','خاموش','شکسته','نامشخص'], 1, 'با انجام عمل خاموش‌کردن، چراغ در وضعیت خاموش قرار می‌گیرد.', stage: 1),
  _MindQuestion('کدام گزینه ترتیب درست از کوچک به بزرگ را نشان می‌دهد؟', ['متر، سانتی‌متر، کیلومتر','سانتی‌متر، متر، کیلومتر','کیلومتر، متر، سانتی‌متر','متر، کیلومتر، سانتی‌متر'], 1, 'هر متر ۱۰۰ سانتی‌متر و هر کیلومتر ۱۰۰۰ متر است؛ ترتیب درست سانتی‌متر، متر، کیلومتر است.', stage: 1),
  _MindQuestion('اگر یک قطار ساعت ۱۴:۲۰ حرکت کند و ۴۰ دقیقه بعد برسد، زمان رسیدن چه ساعتی است؟', ['۱۴:۴۰','۱۴:۵۰','۱۵:۰۰','۱۵:۱۰'], 2, '۲۰ دقیقه تا ساعت ۱۵ و ۲۰ دقیقهٔ دیگر پس از آن؛ زمان رسیدن ۱۵:۰۰ است.', stage: 2),
  _MindQuestion('سه جعبه داریم: یکی فقط سیب، یکی فقط پرتقال و یکی مخلوط. برچسب هر سه اشتباه است. با برداشتن یک میوه از کدام جعبه می‌توان همه را تشخیص داد؟', ['جعبهٔ سیب','جعبهٔ پرتقال','جعبهٔ مخلوط','با یک برداشت ممکن نیست'], 2, 'از جعبه‌ای که برچسب مخلوط دارد بردارید؛ چون برچسب غلط است، محتویات آن تک‌نوعی است و دو جعبهٔ دیگر نیز با حذف حالت‌ها مشخص می‌شوند.', stage: 2),
  _MindQuestion('یک عدد را ۵ واحد زیاد و سپس ۵ واحد کم می‌کنیم. نسبت به عدد اول چه تغییری کرده است؟', ['۵ واحد بیشتر','۵ واحد کمتر','بدون تغییر','دو برابر شده'], 2, 'افزودن و سپس کم‌کردن همان مقدار، اثر همدیگر را خنثی می‌کنند.', stage: 2),
  _MindQuestion('در یک جدول، هر خانه نسبت به خانهٔ سمت چپ خود ۳ واحد بیشتر است. اگر خانهٔ اول ۷ باشد، خانهٔ چهارم چند است؟', ['۱۳','۱۶','۱۹','۲۱'], 1, '۷، ۱۰، ۱۳ و ۱۶؛ پس خانهٔ چهارم ۱۶ است.', stage: 2),
  _MindQuestion('دو دستگاه در هر دقیقه به‌ترتیب ۴ و ۶ قطعه می‌سازند. با هم در ۵ دقیقه چند قطعه می‌سازند؟', ['۱۰','۲۰','۴۰','۵۰'], 3, 'در هر دقیقه ۱۰ قطعه تولید می‌شود؛ در ۵ دقیقه ۵۰ قطعه.', stage: 3),
  _MindQuestion('اگر امروز پنجشنبه باشد، ۲۵ روز دیگر چه روزی است؟', ['شنبه','یکشنبه','دوشنبه','سه‌شنبه'], 2, '۲۵ روز برابر ۳ هفته و ۴ روز است؛ پنجشنبه با چهار روز جلو رفتن به دوشنبه می‌رسد.', stage: 3),
  _MindQuestion('یک مستطیل به دو مستطیل هم‌اندازه تقسیم شده است. اگر مساحت کل ۴۸ واحد مربع باشد، مساحت هر قسمت چقدر است؟', ['۱۲','۱۸','۲۴','۳۶'], 2, 'دو قسمت هم‌اندازه‌اند؛ ۴۸ تقسیم بر ۲ برابر با ۲۴ است.', stage: 3),
  _MindQuestion('اگر ۶ بسته هرکدام ۸ کارت داشته باشند و ۵ کارت استفاده شوند، چند کارت باقی می‌ماند؟', ['۳۸','۴۰','۴۳','۴۸'], 2, '۶ × ۸ برابر ۴۸ کارت است؛ با کم‌کردن ۵ کارت، ۴۳ کارت باقی می‌ماند.', stage: 3),
  _MindQuestion('در یک گروه ۱۲ نفره، یک‌سوم افراد غایب‌اند. چند نفر حاضرند؟', ['۴','۶','۸','۹'], 2, 'یک‌سوم ۱۲ برابر ۴ است؛ ۱۲ منهای ۴ برابر ۸ نفر حاضر.', stage: 4),
  _MindQuestion('یک سکهٔ سالم را دو بار پرتاب می‌کنیم. احتمال آمدن دو شیر چقدر است؟', ['۱/۲','۱/۳','۱/۴','۱/۸'], 2, 'چهار حالت هم‌احتمال وجود دارد و فقط یکی از آن‌ها دو شیر است؛ احتمال ۱/۴.', stage: 4),
  _MindQuestion('در یک صف، نیما از ابتدا نفر پنجم و از انتها نفر چهارم است. چند نفر در صف هستند؟', ['۷','۸','۹','۱۰'], 1, 'نیما یک‌بار در هر دو شمارش آمده است؛ ۵ + ۴ − ۱ برابر ۸ نفر.', stage: 4),
  _MindQuestion('اگر A از B بلندتر و B از C بلندتر باشد، کدام گزاره حتماً درست است؟', ['C از A بلندتر است','A از C بلندتر است','A و C هم‌قدند','نمی‌توان مقایسه کرد'], 1, 'رابطهٔ بلندتر بودن انتقال‌پذیر است؛ بنابراین A از C بلندتر است.', stage: 4),
  _MindQuestion('در یک رمز، هر عدد با دو برابر خودش جایگزین می‌شود. رمز عددهای ۳، ۵ و ۸ چیست؟', ['۶، ۱۰، ۱۶','۵، ۷، ۱۰','۹، ۲۵، ۶۴','۳، ۱۰، ۱۸'], 0, 'هر عدد را در ۲ ضرب می‌کنیم: ۶، ۱۰ و ۱۶.', stage: 5),
  _MindQuestion('یک مکعب را از بیرون رنگ می‌کنیم و سپس به ۲۷ مکعب کوچک مساوی تقسیم می‌کنیم. چند مکعب کوچک دقیقاً دو وجه رنگ‌شده دارند؟', ['۸','۱۲','۱۸','۲۴'], 1, 'مکعب‌های دارای دقیقاً دو وجه رنگ‌شده روی یال‌ها و به‌جز گوشه‌ها هستند؛ ۱۲ یال و در هر یال یک مکعب میانی داریم.', stage: 5),
  _MindQuestion('در یک رمز، جایگاه حروف الفبا به عدد تبدیل می‌شود (A=1). مجموع ارزش حروف CAB چند است؟', ['۵','۶','۷','۸'], 1, 'C برابر ۳، A برابر ۱ و B برابر ۲ است؛ مجموع ۶ می‌شود.', stage: 5),
  _MindQuestion('یک مخزن با شیر اول در ۶ ساعت و با شیر دوم در ۳ ساعت پر می‌شود. اگر هر دو هم‌زمان و با نرخ ثابت باز باشند، مخزن در چند ساعت پر می‌شود؟', ['۱ ساعت','۱٫۵ ساعت','۲ ساعت','۴ ساعت'], 2, 'نرخ‌ها یک‌ششم و یک‌سوم مخزن در ساعت‌اند؛ مجموع یک‌دوم مخزن در ساعت است، پس زمان ۲ ساعت.', stage: 5),

  _MindQuestion('دنبالهٔ ۴، ۷، ۱۰، ۱۳، ؟ را کامل کن.', ['۱۵','۱۶','۱۷','۱۸'], 1, 'در هر گام ۳ واحد اضافه می‌شود؛ عدد بعدی ۱۶ است.', stage: 1),
  _MindQuestion('کدام مورد با بقیه از نظر تعداد ضلع متفاوت است؟', ['پنج‌ضلعی','شش‌ضلعی','هفت‌ضلعی','دایره'], 3, 'سه گزینه چندضلعی‌اند و دایره ضلع مستقیم ندارد.', stage: 1),
  _MindQuestion('یک جلسه ساعت ۹:۳۵ آغاز می‌شود و ۵۰ دقیقه طول می‌کشد. چه ساعتی پایان می‌یابد؟', ['۱۰:۱۵','۱۰:۲۰','۱۰:۲۵','۱۰:۳۵'], 2, '۲۵ دقیقه تا ساعت ۱۰ و ۲۵ دقیقه پس از آن؛ پایان جلسه ۱۰:۲۵ است.', stage: 2),
  _MindQuestion('اگر ۳ دفتر ۷۵ هزار تومان باشد و قیمت هر دفتر یکسان باشد، ۴ دفتر چند تومان است؟', ['۸۰ هزار','۹۰ هزار','۱۰۰ هزار','۱۱۰ هزار'], 2, 'قیمت هر دفتر ۲۵ هزار تومان است؛ چهار دفتر ۱۰۰ هزار تومان می‌شود.', stage: 2),
  _MindQuestion('یک عدد سه‌رقمی از رقم‌های ۲، ۴ و ۶ بدون تکرار ساخته می‌شود. چند عدد متفاوت می‌توان ساخت؟', ['۳','۴','۶','۹'], 2, 'برای جایگاه اول ۳ انتخاب، سپس ۲ و در پایان ۱ انتخاب داریم؛ ۳×۲×۱=۶.', stage: 3),
  _MindQuestion('اگر ۸ لیتر آب را به‌طور مساوی در ۵ ظرف بریزیم، سهم هر ظرف چند لیتر است؟', ['۱٫۲','۱٫۴','۱٫۶','۲'], 2, '۸ تقسیم بر ۵ برابر ۱٫۶ لیتر برای هر ظرف است.', stage: 3),
  _MindQuestion('در یک کلاس ۲۰ نفره، ۱۲ نفر زبان انگلیسی و ۹ نفر زبان فرانسه می‌خوانند. دست‌کم چند نفر هر دو زبان را می‌خوانند؟', ['۰','۱','۲','۳'], 1, 'برای کمینهٔ اشتراک، ۱۲+۹−۲۰ را حساب می‌کنیم؛ دست‌کم یک نفر در هر دو گروه است.', stage: 4),
  _MindQuestion('اگر همهٔ مربع‌ها چهارضلعی باشند و هیچ چهارضلعی‌ای دایره نباشد، کدام نتیجه قطعی است؟', ['بعضی مربع‌ها دایره‌اند','هیچ مربعی دایره نیست','همهٔ دایره‌ها مربع‌اند','هیچ نتیجه‌ای ممکن نیست'], 1, 'مربع‌ها زیرمجموعهٔ چهارضلعی‌ها هستند و چهارضلعی‌ها دایره نیستند؛ پس مربع دایره نیست.', stage: 4),
  _MindQuestion('در یک رمز، هر حرف با حرف قبلی الفبا جایگزین می‌شود. کلمهٔ DOG به چه تبدیل می‌شود؟', ['CNF','EPH','CNG','DNE'], 0, 'D به C، O به N و G به F تبدیل می‌شود؛ حاصل CNF است.', stage: 5),
  _MindQuestion('یک مخزن در هر ساعت ۱۵ لیتر آب دریافت می‌کند و هم‌زمان در هر ساعت ۴ لیتر تخلیه می‌شود. پس از ۶ ساعت چند لیتر به آن افزوده شده است؟', ['۵۴','۶۰','۶۶','۹۰'], 2, 'افزایش خالص در هر ساعت ۱۵−۴=۱۱ لیتر است؛ در ۶ ساعت ۶۶ لیتر اضافه می‌شود.', stage: 5),

  _MindQuestion('دنبالهٔ ۵، ۱۰، ۲۰، ۴۰، ؟ را کامل کن.', ['۵۰','۶۰','۷۰','۸۰'], 3, 'هر عدد دو برابر عدد قبلی است؛ ۴۰×۲ برابر ۸۰ می‌شود.', stage: 1),
  _MindQuestion('کدام عدد بر ۲ بخش‌پذیر نیست؟', ['۱۸','۲۲','۲۵','۳۰'], 2, 'عددهای زوج بر ۲ بخش‌پذیرند؛ ۲۵ عددی فرد است.', stage: 1),
  _MindQuestion('یک جلسه ساعت ۹:۴۸ شروع می‌شود و ۳۷ دقیقه طول می‌کشد. چه ساعتی تمام می‌شود؟', ['۱۰:۱۵','۱۰:۲۰','۱۰:۲۵','۱۰:۳۵'], 2, '۱۲ دقیقه تا ساعت ۱۰ و ۲۵ دقیقهٔ دیگر؛ پایان جلسه ۱۰:۲۵ است.', stage: 2),
  _MindQuestion('اگر امروز دوشنبه باشد، ۱۶ روز دیگر چه روزی است؟', ['سه‌شنبه','چهارشنبه','پنجشنبه','جمعه'], 1, '۱۴ روز دو هفته است؛ دو روز دیگر از دوشنبه به چهارشنبه می‌رسیم.', stage: 2),
  _MindQuestion('قیمت هر بلیت ۱۲ هزار تومان است. اگر برای خرید ۷ بلیت، ۱۰ هزار تومان تخفیف بگیریم، مبلغ پرداختی چقدر است؟', ['۶۴ هزار','۷۰ هزار','۷۴ هزار','۸۴ هزار'], 2, 'هفت بلیت ۸۴ هزار تومان است؛ با کسر ۱۰ هزار تومان، مبلغ ۷۴ هزار تومان می‌شود.', stage: 3),
  _MindQuestion('یک روبان ۴ متری به ۵ قسمت مساوی بریده می‌شود. طول هر قسمت چند سانتی‌متر است؟', ['۶۰','۷۰','۸۰','۱۰۰'], 2, '۴ متر برابر ۴۰۰ سانتی‌متر است؛ ۴۰۰ تقسیم بر ۵ برابر ۸۰ سانتی‌متر است.', stage: 3),
  _MindQuestion('در جعبه‌ای ۴ مهرهٔ سفید و ۳ مهرهٔ سیاه است. احتمال بیرون‌آوردن مهرهٔ سیاه چقدر است؟', ['۱/۷','۳/۷','۴/۷','۳/۴'], 1, 'سه مهره از مجموع هفت مهره سیاه‌اند؛ احتمال ۳/۷ است.', stage: 4),
  _MindQuestion('در گروهی ۳۰ نفره، ۱۸ نفر شطرنج و ۱۴ نفر برنامه‌نویسی تمرین می‌کنند؛ ۷ نفر هر دو را انجام می‌دهند. چند نفر دست‌کم یکی از این دو فعالیت را انجام می‌دهند؟', ['۲۱','۲۵','۲۸','۳۲'], 1, 'با اصل شمول و عدم شمول: ۱۸+۱۴−۷ برابر ۲۵ نفر است.', stage: 4),
  _MindQuestion('در یک رمز، هر حرف با حرف قبلی الفبا جایگزین می‌شود. واژهٔ LION چه می‌شود؟', ['KHNM','KJNM','KHOM','JHNM'], 0, 'L به K، I به H، O به N و N به M تبدیل می‌شود؛ حاصل KHNM است.', stage: 5),
  _MindQuestion('یک مکعب بزرگ با ضلع ۴ واحد از مکعب‌های کوچک هم‌اندازه ساخته و سطح بیرونی آن رنگ می‌شود. چند مکعب کوچک دقیقاً یک وجه رنگ‌شده دارند؟', ['۸','۱۶','۲۴','۳۲'], 2, 'روی هر یک از ۶ وجه، مکعب‌های داخلیِ وجه (۴−۲)×(۴−۲)=۴ عدد هستند؛ ۶×۴ برابر ۲۴.', stage: 5),

];

class MindRoomPage extends StatelessWidget {
  const MindRoomPage({super.key, required this.onScore, required this.stage});
  final void Function(int, int, int) onScore;
  final int stage;
  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Column(children: [
      Material(
        color: Colors.transparent,
        child: TabBar(
          isScrollable: true,
          tabs: const [
            Tab(icon: Icon(Icons.psychology_alt), text: 'منطق و استدلال'),
            Tab(icon: Icon(Icons.memory), text: 'حافظهٔ توالی'),
            Tab(icon: Icon(Icons.menu_book), text: 'امکانات و قواعد'),
          ],
        ),
      ),
      Expanded(child: TabBarView(children: [
        _QuizExperience(title:'اتاق ذهن', subtitle:'چالش‌های مرحله‌ای منطق و استدلال؛ پس از هر پاسخ، دلیل جواب را ببین.', opponentMode:false, onScore:onScore, stage:stage),
        _MemorySequenceChallenge(onScore:onScore, stage:stage),
        _GameGuidePage(
          title: 'راهنمای اتاق ذهن',
          subtitle: 'پیش از شروع، شیوهٔ بازی، امتیازها و مسیر پیشرفت را مرور کن.',
          sections: const [
            _GuideSection(Icons.lightbulb_outline, 'منطق و استدلال', 'در هر دور ۶ پرسش متناسب با مرحله می‌بینی. گزینهٔ درست را انتخاب کن؛ پس از پاسخ، توضیح راه‌حل نمایش داده می‌شود. برای هر پاسخ درست ۱۰ امتیاز می‌گیری و پاسخ نادرست امتیاز مثبت ندارد.'),
            _GuideSection(Icons.memory, 'حافظهٔ توالی', 'در هر بازی ۵ دور انجام می‌دهی. توالی نمادها در مرحلهٔ اول ۳٫۲ ثانیه و در مرحلهٔ پنجم ۲٫۴ ثانیه نمایش داده می‌شود؛ سپس باید توالی درست را از میان ۴ گزینه پیدا کنی. طول توالی از ۳ تا ۷ نماد افزایش می‌یابد و زمان نمایش متناسب با مرحله کاهش می‌یابد. هر پاسخ درست ۱۰ امتیاز دارد.'),
            _GuideSection(Icons.emoji_events_outlined, 'رکورد و دستاورد', 'پاسخ‌های درست پیاپی، بهترین زنجیره را می‌سازند. دور بی‌نقص زمانی ثبت می‌شود که تمام پرسش‌های همان حالت را درست پاسخ بدهی. رکوردهای منطق و حافظه در مسیر پیشرفت بازی ثبت می‌شوند.'),
            _GuideSection(Icons.trending_up, 'مراحل و پیشرفت', 'پیشرفت اتاق ذهن مستقل از نبرد نخبگان محاسبه می‌شود. با تکمیل دورها، مراحل بعدی و مجموعه پرسش‌های مربوط به آن‌ها به‌تدریج در دسترس قرار می‌گیرند.'),
            _GuideSection(Icons.savings_outlined, 'هزینه و قوانین عمومی', 'ورود و پاسخ‌گویی رایگان است و شروع دور از موجودی گلد چیزی کم نمی‌کند. برای ثبت نتیجه، دور را تا صفحهٔ نتیجه ادامه بده.'),
          ],
        ),
      ])),
    ]),
  );
}


class _GuideSection {
  const _GuideSection(this.icon, this.title, this.body);
  final IconData icon;
  final String title;
  final String body;
}

class _GameGuidePage extends StatelessWidget {
  const _GameGuidePage({required this.title, required this.subtitle, required this.sections});
  final String title;
  final String subtitle;
  final List<_GuideSection> sections;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(title, style: TextStyle(color: accent, fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Text(subtitle, style: const TextStyle(color: Colors.white70, height: 1.6)),
        const SizedBox(height: 14),
        ...sections.map((section) => Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _mindPanel,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: accent.withValues(alpha: .25)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(section.icon, color: accent, size: 23),
            const SizedBox(width: 11),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(section.title, style: TextStyle(color: accent, fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 5),
              Text(section.body, style: const TextStyle(color: Colors.white70, height: 1.65, fontSize: 13)),
            ])),
          ]),
        )),
      ],
    );
  }
}

class _MemorySequenceChallenge extends StatefulWidget {
  const _MemorySequenceChallenge({required this.onScore, required this.stage});
  final void Function(int, int, int) onScore;
  final int stage;
  @override State<_MemorySequenceChallenge> createState() => _MemorySequenceChallengeState();
}

class _MemorySequenceChallengeState extends State<_MemorySequenceChallenge> {
  static const _symbols = ['●', '◆', '▲', '■'];
  static const _digitLabels = ['۱', '۲', '۳', '۴'];
  static const _roundCount = 5;
  int _round = 0, _score = 0, _streak = 0, _bestStreak = 0;
  int? _selected;
  Timer? _revealTimer;
  bool _showingSequence = true, _finished = false, _saved = false;
  late List<int> _sequence;
  late List<List<int>> _choices;

  int get _sequenceLength => widget.stage + 2;
  Duration get _revealDuration => Duration(milliseconds: 3200 - (widget.stage - 1) * 200);

  @override
  void initState() {
    super.initState();
    _prepareRound();
  }

  List<int> _randomSequence() {
    final random = Random();
    return List<int>.generate(_sequenceLength, (_) => random.nextInt(_symbols.length));
  }

  String _sequenceText(List<int> sequence) =>
      sequence.map((value) => _symbols[value]).join('   ');

  void _prepareRound() {
    _revealTimer?.cancel();
    _sequence = _randomSequence();
    _choices = <List<int>>[_sequence];
    while (_choices.length < 4) {
      final candidate = _randomSequence();
      if (!_choices.any((choice) => _sameSequence(choice, candidate))) {
        _choices.add(candidate);
      }
    }
    _choices.shuffle(Random());
    _selected = null;
    _showingSequence = true;
    _revealTimer = Timer(_revealDuration, () {
      _revealTimer = null;
      if (mounted && !_finished && _selected == null && _showingSequence) {
        setState(() => _showingSequence = false);
      }
    });
  }

  bool _sameSequence(List<int> first, List<int> second) {
    if (first.length != second.length) return false;
    for (var i = 0; i < first.length; i++) {
      if (first[i] != second[i]) return false;
    }
    return true;
  }

  void _choose(int choice) {
    if (_showingSequence || _selected != null || _finished) return;
    setState(() {
      _selected = choice;
      if (_sameSequence(_choices[choice], _sequence)) {
        _score += 10;
        _streak++;
        if (_streak > _bestStreak) _bestStreak = _streak;
      } else {
        _streak = 0;
      }
    });
  }

  void _next() {
    if (_selected == null) return;
    if (_round == _roundCount - 1) {
      setState(() => _finished = true);
      if (!_saved) {
        _saved = true;
        widget.onScore(_score, _score == _roundCount * 10 ? 1 : 0, _bestStreak);
      }
      return;
    }
    setState(() {
      _round++;
      _prepareRound();
    });
  }

  void _restart() {
    setState(() {
      _round = 0;
      _score = 0;
      _streak = 0;
      _bestStreak = 0;
      _finished = false;
      _saved = false;
      _prepareRound();
    });
  }

  @override
  void dispose() {
    _revealTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('حافظهٔ توالی', style: TextStyle(color: accent, fontSize: 22, fontWeight: FontWeight.w900)),
      const SizedBox(height: 6),
      Text('در هر دور، ترتیب نمادها را به خاطر بسپار و سپس همان توالی را از میان گزینه‌ها پیدا کن. با بالاتر رفتن مرحله، توالی طولانی‌تر و زمان نمایش کوتاه‌تر می‌شود.',
        style: const TextStyle(color: Colors.white70, height: 1.6)),
      const SizedBox(height: 6),
      Text('زمان نمایش این مرحله: ${(_revealDuration.inMilliseconds / 1000).toStringAsFixed(1)} ثانیه • ${_sequenceLength} نماد',
        style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: Colors.green.withValues(alpha: .10), borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.greenAccent.withValues(alpha: .25))),
        child: const Text('این چالش رایگان است و هیچ سکه‌ای کسر نمی‌کند.',
          style: TextStyle(color: Colors.white70, fontSize: 12)),
      ),
      const SizedBox(height: 16),
      if (!_finished) ...[
        LinearProgressIndicator(value: (_round + 1) / _roundCount, color: accent, backgroundColor: Colors.white12),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('دور ${_round + 1} از $_roundCount', style: const TextStyle(color: Colors.white70)),
          Text('امتیاز: $_score', style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: _mindPanel, borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withValues(alpha: .35))),
          child: Column(children: [
            Text(_showingSequence ? 'توالی را به خاطر بسپار' : 'کدام توالی را دیدی؟',
              style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Text(_showingSequence ? _sequenceText(_sequence) : '؟   ؟   ؟',
              textAlign: TextAlign.center, style: TextStyle(color: accent, fontSize: 30, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(_showingSequence ? 'پس از پایان زمان نمایش پنهان می‌شود' : 'توالی درست را انتخاب کن',
              style: const TextStyle(color: Colors.white54, fontSize: 12)),
          ]),
        ),
        const SizedBox(height: 14),
        ...List.generate(_choices.length, (index) {
          final isCorrect = _sameSequence(_choices[index], _sequence);
          final isChosen = _selected == index;
          var border = Colors.white24;
          if (_selected != null && isCorrect) border = Colors.greenAccent;
          if (isChosen && !isCorrect) border = Colors.redAccent;
          return Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: OutlinedButton(
              onPressed: _showingSequence || _selected != null ? null : () => _choose(index),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                side: BorderSide(color: border, width: 1.4),
                backgroundColor: isChosen ? Colors.white10 : Colors.transparent,
              ),
              child: Row(children: [
                Text('${index + 1}.', style: const TextStyle(color: Colors.white54)),
                const SizedBox(width: 12),
                Expanded(child: Text(_showingSequence ? '•••••••' : _sequenceText(_choices[index]),
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, letterSpacing: 2))),
                if (_selected != null && isCorrect) const Icon(Icons.check_circle, color: Colors.greenAccent),
                if (isChosen && !isCorrect) const Icon(Icons.cancel, color: Colors.redAccent),
              ]),
            ),
          );
        }),
        if (_selected != null)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(
            _sameSequence(_choices[_selected!], _sequence)
              ? 'آفرین؛ ترتیب را درست به خاطر سپردی.'
              : 'توالی درست: ${_sequenceText(_sequence)}',
            style: const TextStyle(color: Colors.white70, height: 1.5))),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: FilledButton(
          onPressed: _selected == null ? null : _next,
          child: Text(_round == _roundCount - 1 ? 'نمایش نتیجه' : 'دور بعدی'))),
      ] else ...[
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: _mindPanel, borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: .4))),
          child: Column(children: [
            Icon(Icons.memory, color: accent, size: 50),
            const SizedBox(height: 10),
            Text('تمرین حافظه تمام شد', style: TextStyle(color: accent, fontSize: 21, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            Text('امتیاز: $_score از ${_roundCount * 10}', style: const TextStyle(fontSize: 18)),
            Text('پاسخ درست: ${_score ~/ 10} از $_roundCount', style: const TextStyle(color: Colors.white70)),
            Text('بهترین زنجیره: $_bestStreak', style: const TextStyle(color: Colors.white60)),
            if (_score == _roundCount * 10)
              const Padding(padding: EdgeInsets.only(top: 8),
                child: Text('⭐ حافظهٔ بی‌نقص!', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold))),
          ]),
        ),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: _restart, icon: const Icon(Icons.refresh), label: const Text('تمرین دوباره'))),
      ],
    ]);
  }
}
class BrainArenaPage extends StatelessWidget {
  const BrainArenaPage({super.key, required this.onScore, required this.stage});
  final void Function(int, int, int) onScore;
  final int stage;
  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Column(children: [
      Material(
        color: Colors.transparent,
        child: TabBar(isScrollable: true, tabs: const [
          Tab(icon: Icon(Icons.sports_esports), text: 'دوئل مرحله‌ای'),
          Tab(icon: Icon(Icons.timer), text: 'دوئل سرعت'),
          Tab(icon: Icon(Icons.menu_book), text: 'امکانات و قواعد'),
        ]),
      ),
      Expanded(child: TabBarView(children: [
        _QuizExperience(title:'نبرد نخبگان', subtitle:'رقابت تمرینی مرحله‌ای و محلی؛ امتیاز خودت را با حریف رایانه‌ای مقایسه کن.', opponentMode:true, onScore:onScore, stage:stage),
        _TimedBrainDuel(onScore:onScore, stage:stage),
        _GameGuidePage(
          title: 'راهنمای نبرد نخبگان',
          subtitle: 'قواعد رقابت، شیوهٔ محاسبهٔ امتیاز و محدودیت‌های حالت تمرینی.',
          sections: const [
            _GuideSection(Icons.sports_esports, 'دوئل مرحله‌ای', 'در هر دور ۶ پرسش از مرحلهٔ فعلی پاسخ می‌دهی. هر پاسخ درست ۱۰ امتیاز دارد. پس از هر پاسخ، انتخاب و نتیجهٔ حریف تمرینی نیز نمایش داده می‌شود.'),
            _GuideSection(Icons.timer, 'دوئل سرعت', 'برای هر پرسش ۱۲ ثانیه فرصت داری. پاسخ درست ۱۰ امتیاز پایه به‌علاوهٔ حداکثر ۵ امتیاز سرعت دارد؛ هرچه زودتر پاسخ بدهی، پاداش بیشتری می‌گیری. پاسخ نادرست یا پایان زمان امتیاز آن پرسش را صفر می‌کند.'),
            _GuideSection(Icons.smart_toy_outlined, 'حریف تمرینی', 'حریف در حال حاضر شبیه‌سازی محلی است و آنلاین یا هوش مصنوعی مستقل نیست. شانس پاسخ صحیح آن با مرحله افزایش می‌یابد: ۳۵، ۴۵، ۵۵، ۶۵ و ۷۵ درصد.'),
            _GuideSection(Icons.emoji_events_outlined, 'برد، مساوی و رکورد', 'در پایان هر دور، امتیاز تو با امتیاز حریف مقایسه می‌شود. امتیاز برابر مساوی است. بهترین زنجیرهٔ پاسخ صحیح و دورهای بی‌نقص نیز در پیشرفت بازی ثبت می‌شوند.'),
            _GuideSection(Icons.trending_up, 'مراحل و هزینه', 'مسیر پیشرفت نبرد نخبگان مستقل از اتاق ذهن است. ورود و پاسخ‌گویی رایگان است و هیچ گلدی برای شروع دور کسر نمی‌شود. نتیجه پس از رسیدن به صفحهٔ پایان دور ذخیره می‌شود.'),
          ],
        ),
      ])),
    ]),
  );
}

class _TimedBrainDuel extends StatefulWidget {
  const _TimedBrainDuel({required this.onScore, required this.stage});
  final void Function(int, int, int) onScore;
  final int stage;
  @override State<_TimedBrainDuel> createState() => _TimedBrainDuelState();
}

class _TimedBrainDuelState extends State<_TimedBrainDuel> {
  static const _secondsPerQuestion = 12;
  static const _opponentAccuracyByStage = [35, 45, 55, 65, 75];
  Timer? _timer;
  late List<_MindQuestion> _questions;
  int _index = 0, _remaining = _secondsPerQuestion;
  int _score = 0, _opponentScore = 0, _correctCount = 0, _speedBonusTotal = 0;
  int _streak = 0, _bestStreak = 0;
  int? _selected, _opponentChoice;
  bool? _opponentCorrect;
  bool _timedOut = false, _finished = false, _saved = false;

  _MindQuestion get _question => _questions[_index];

  @override
  void initState() {
    super.initState();
    _questions = _stageQuestions()..shuffle(Random());
    _startClock();
  }

  List<_MindQuestion> _stageQuestions() =>
      _brainQuestions.where((question) => question.stage == widget.stage).toList();

  void _startClock() {
    _timer?.cancel();
    _remaining = _secondsPerQuestion;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _finished || _selected != null) {
        timer.cancel();
        return;
      }
      if (_remaining <= 1) {
        timer.cancel();
        _expireQuestion();
      } else {
        setState(() => _remaining--);
      }
    });
  }

  void _resolveOpponent() {
    final chance = _opponentAccuracyByStage[widget.stage - 1];
    final correct = Random().nextInt(100) < chance;
    _opponentCorrect = correct;
    if (correct) {
      _opponentChoice = _question.answer;
      _opponentScore += 10;
    } else {
      final wrong = List<int>.generate(_question.options.length, (i) => i)
        ..remove(_question.answer);
      _opponentChoice = wrong[Random().nextInt(wrong.length)];
    }
  }

  void _answer(int choice) {
    if (_selected != null || _finished || _timedOut) return;
    _timer?.cancel();
    setState(() {
      _selected = choice;
      _resolveOpponent();
      if (choice == _question.answer) {
        final speedBonus = min(_remaining, 5);
        _score += 10 + speedBonus;
        _speedBonusTotal += speedBonus;
        _correctCount++;
        _streak++;
        if (_streak > _bestStreak) _bestStreak = _streak;
      } else {
        _streak = 0;
      }
    });
  }

  void _expireQuestion() {
    if (!mounted || _selected != null || _finished) return;
    setState(() {
      _timedOut = true;
      _streak = 0;
      _resolveOpponent();
    });
  }

  void _next() {
    if (_selected == null && !_timedOut) return;
    if (_index == _questions.length - 1) {
      setState(() => _finished = true);
      if (!_saved) {
        _saved = true;
        widget.onScore(_score, _correctCount == _questions.length ? 1 : 0, _bestStreak);
      }
      return;
    }
    setState(() {
      _index++;
      _selected = null;
      _opponentChoice = null;
      _opponentCorrect = null;
      _timedOut = false;
      _startClock();
    });
  }

  void _restart() {
    _timer?.cancel();
    setState(() {
      _questions = _stageQuestions()..shuffle(Random());
      _index = 0;
      _score = 0;
      _opponentScore = 0;
      _correctCount = 0;
      _speedBonusTotal = 0;
      _streak = 0;
      _bestStreak = 0;
      _selected = null;
      _opponentChoice = null;
      _opponentCorrect = null;
      _timedOut = false;
      _finished = false;
      _saved = false;
      _startClock();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final resolved = _selected != null || _timedOut;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('دوئل سرعت', style: TextStyle(color: accent, fontSize: 23, fontWeight: FontWeight.w900)),
      const SizedBox(height: 6),
      const Text('برای هر پرسش ۱۲ ثانیه فرصت داری. پاسخ درست ۱۰ امتیاز دارد و پاسخ سریع تا ۵ امتیاز اضافه می‌گیرد.',
        style: TextStyle(color: Colors.white70, height: 1.6)),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: Colors.green.withValues(alpha: .10), borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.greenAccent.withValues(alpha: .25))),
        child: const Text('ورود و پاسخ‌گویی رایگان است؛ هیچ سکه‌ای کسر نمی‌شود.',
          style: TextStyle(color: Colors.white70, fontSize: 12)),
      ),
      const SizedBox(height: 16),
      if (!_finished) ...[
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('پرسش ${_index + 1} از ${_questions.length}', style: const TextStyle(color: Colors.white70)),
          Text('زمان: $_remaining ثانیه', style: TextStyle(
            color: _remaining <= 4 ? Colors.redAccent : accent, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: _remaining / _secondsPerQuestion,
          color: _remaining <= 4 ? Colors.redAccent : accent, backgroundColor: Colors.white12),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('تو: $_score', style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
          Text('حریف تمرینی: $_opponentScore', style: const TextStyle(color: Colors.lightBlueAccent)),
        ]),
        const SizedBox(height: 16),
        Container(padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: _mindPanel, borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withValues(alpha: .35))),
          child: Text(_question.prompt, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.6))),
        const SizedBox(height: 14),
        ...List.generate(_question.options.length, (i) {
          final correct = i == _question.answer;
          final chosen = _selected == i;
          var border = Colors.white24;
          if (resolved && correct) border = Colors.greenAccent;
          if (chosen && !correct) border = Colors.redAccent;
          return Padding(padding: const EdgeInsets.only(bottom: 9), child: OutlinedButton(
            onPressed: resolved ? null : () => _answer(i),
            style: OutlinedButton.styleFrom(alignment: Alignment.centerRight,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
              side: BorderSide(color: border, width: 1.4)),
            child: Row(children: [
              Expanded(child: Text(_question.options[i], style: const TextStyle(fontSize: 16))),
              if (resolved && correct) const Icon(Icons.check_circle, color: Colors.greenAccent),
              if (chosen && !correct) const Icon(Icons.cancel, color: Colors.redAccent),
            ]),
          ));
        }),
        if (resolved) ...[
          Text(_timedOut ? 'زمان تمام شد؛ این پرسش بدون امتیاز ثبت شد.' :
            (_selected == _question.answer ? 'پاسخ درست؛ ${10 + min(_remaining, 5)} امتیاز گرفتی (شامل پاداش سرعت).' : 'پاسخ درست: ${_question.options[_question.answer]}'),
            style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 5),
          Text('حریف تمرینی: ${_question.options[_opponentChoice!]} • ${_opponentCorrect! ? 'درست' : 'نادرست'}',
            style: const TextStyle(color: Colors.lightBlueAccent, fontSize: 12)),
        ],
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: FilledButton(
          onPressed: resolved ? _next : null,
          child: Text(_index == _questions.length - 1 ? 'نمایش نتیجه' : 'پرسش بعدی'))),
      ] else ...[
        Container(padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: _mindPanel, borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: .4))),
          child: Column(children: [
            Icon(Icons.timer, color: accent, size: 50),
            const SizedBox(height: 10),
            Text(_score > _opponentScore ? 'دوئل را بردی!' :
              _score == _opponentScore ? 'دوئل مساوی شد.' : 'حریف جلو افتاد',
              style: TextStyle(color: accent, fontSize: 21, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            Text('امتیاز تو: $_score', style: const TextStyle(fontSize: 18)),
            Text('پاداش سرعت: +$_speedBonusTotal', style: const TextStyle(color: Colors.greenAccent)),
            Text('حداکثر امتیاز ممکن: ${_questions.length * 15}', style: const TextStyle(color: Colors.white54, fontSize: 12)),
            Text('امتیاز حریف تمرینی: $_opponentScore', style: const TextStyle(color: Colors.lightBlueAccent)),
            Text('پاسخ درست: $_correctCount از ${_questions.length}', style: const TextStyle(color: Colors.white70)),
            Text('بهترین زنجیره: $_bestStreak', style: const TextStyle(color: Colors.white60)),
            if (_correctCount == _questions.length)
              const Padding(padding: EdgeInsets.only(top: 8),
                child: Text('⭐ دور بی‌نقص!', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold))),
          ])),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: _restart, icon: const Icon(Icons.refresh), label: const Text('شروع دوباره'))),
      ],
    ]);
  }
}
class _QuizExperience extends StatefulWidget {
  const _QuizExperience({required this.title, required this.subtitle, required this.opponentMode, required this.onScore, required this.stage});
  final String title, subtitle; final bool opponentMode; final void Function(int, int, int) onScore; final int stage;
  @override State<_QuizExperience> createState()=>_QuizExperienceState();
}
class _QuizExperienceState extends State<_QuizExperience> {
  int _index=0, _score=0, _opponentScore=0, _currentStreak=0, _bestStreak=0;
  int? _selected;
  bool? _opponentAnsweredCorrectly;
  int? _opponentChoice;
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
  List<_MindQuestion> _questionsForStage(int value) => (widget.opponentMode ? _brainQuestions : _mindQuestions).where((q) => q.stage == value).toList();
  _MindQuestion get _question => _roundQuestions[_index];
  static const _opponentAccuracyByStage = [35, 45, 55, 65, 75];
  void _answer(int choice) {
    if (_selected!=null || _finished) return;
    final opponentChance = _opponentAccuracyByStage[widget.stage - 1];
    setState(() {
      _selected=choice;
      if(choice==_question.answer) { _score+=10; _currentStreak++; if(_currentStreak>_bestStreak) _bestStreak=_currentStreak; }
      else { _currentStreak=0; }
      if(widget.opponentMode) {
        final rivalIsCorrect = Random().nextInt(100) < opponentChance;
        _opponentAnsweredCorrectly = rivalIsCorrect;
        if (rivalIsCorrect) {
          _opponentChoice = _question.answer;
          _opponentScore += 10;
        } else {
          final wrongChoices = List<int>.generate(_question.options.length, (i) => i)..remove(_question.answer);
          _opponentChoice = wrongChoices[Random().nextInt(wrongChoices.length)];
        }
      }
    });
  }
  void _next() {
    if(_selected==null) return;
    if(_index==_roundQuestions.length-1) { setState(()=>_finished=true); if(!_saved){_saved=true;widget.onScore(_score, _score == _roundQuestions.length * 10 ? 1 : 0, _bestStreak);} }
    else { setState((){_index++;_selected=null;_opponentAnsweredCorrectly=null;_opponentChoice=null;}); }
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
      _currentStreak = 0;
      _bestStreak = 0;
      _selected = null;
      _opponentAnsweredCorrectly = null;
      _opponentChoice = null;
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
      const SizedBox(height:8),
      Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:9),decoration:BoxDecoration(color:Colors.green.withValues(alpha:.10),borderRadius:BorderRadius.circular(10),border:Border.all(color:Colors.greenAccent.withValues(alpha:.25))),child:const Row(children:[Icon(Icons.check_circle_outline,color:Colors.greenAccent,size:17),SizedBox(width:8),Expanded(child:Text('ورود و پاسخ‌گویی رایگان است؛ هیچ سکه‌ای برای این دور کسر نمی‌شود.',style:TextStyle(color:Colors.white70,fontSize:12,height:1.5))) ])),
      const SizedBox(height:18),
      if(!_finished)...[
        LinearProgressIndicator(value:(_index+1)/_roundQuestions.length,color:accent,backgroundColor:Colors.white12),
        const SizedBox(height:12),
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
          Text('پرسش ${_index+1} از ${_roundQuestions.length}',style:const TextStyle(color:Colors.white70)),
          Text('امتیاز: $_score',style:TextStyle(color:accent,fontWeight:FontWeight.bold)),
        ]),
        if(widget.opponentMode)...[
          const SizedBox(height:6),
          Text('حریف تمرینی شبیه‌سازی‌شده • سطح ${widget.stage}: $_opponentScore',style:const TextStyle(color:Colors.lightBlueAccent)),
          if (_opponentAnsweredCorrectly != null) ...[
            const SizedBox(height:5),
            Text('پاسخ حریف: ${_question.options[_opponentChoice!]} • ${_opponentAnsweredCorrectly! ? 'درست' : 'نادرست'}',
              style: TextStyle(color: _opponentAnsweredCorrectly! ? Colors.greenAccent : Colors.orangeAccent, fontSize: 12)),
          ],
        ],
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
          Text(widget.opponentMode?(_score>_opponentScore?'این دور را بردی!':_score==_opponentScore?'این دور مساوی شد.':'حریف این دور جلو افتاد'):'تمرین به پایان رسید',style:TextStyle(fontSize:21,fontWeight:FontWeight.w900,color:accent)),
          const SizedBox(height:12),Text('امتیاز تو: $_score از $total',style:const TextStyle(fontSize:17)),
          if(widget.opponentMode)Text('امتیاز حریف تمرینی سطح ${widget.stage}: $_opponentScore',style:const TextStyle(color:Colors.lightBlueAccent)),
          const SizedBox(height:8),Text('پاسخ درست: ${_score~/10} از ${_roundQuestions.length}',style:const TextStyle(color:Colors.white70)),
          const SizedBox(height:5),Text('بهترین پاسخ پیاپی: $_bestStreak',style:const TextStyle(color:Colors.white60)),
          if(_score == total) const Padding(padding:EdgeInsets.only(top:8),child:Text('⭐ دور بی‌نقص!',style:TextStyle(color:Colors.amber,fontWeight:FontWeight.bold))),
        ])),
        const SizedBox(height:16),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_restart,icon:const Icon(Icons.refresh),label:const Text('شروع دوباره'))),
      ],
    ]));
  }
}
