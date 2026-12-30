import 'package:flutter/material.dart';
import '../services/advertisement_service.dart';
import '../services/gapino_backend.dart';
const _panel = Color(0xFF1A1416);
class AdCenterPage extends StatefulWidget {
 const AdCenterPage({super.key});
 @override State<AdCenterPage> createState()=>_AdCenterPageState();
}
class _AdCenterPageState extends State<AdCenterPage> {
 final title=TextEditingController(), description=TextEditingController(), category=TextEditingController(text:'عمومی'), image=TextEditingController(), contact=TextEditingController();
 List<Map<String,dynamic>> packages=[], ads=[];
 String? selected,error;
 bool loading=true,sending=false;
 @override void initState(){super.initState();load();}
 Future<void> load() async {
  setState(()=>loading=true);
  try {
   final p=await AdvertisementService.instance.activePackages();
   final a=GapinoBackend.currentUser==null?<Map<String,dynamic>>[]:await AdvertisementService.instance.myAdvertisements();
   if(!mounted)return;
   setState(() { packages=p; ads=a; selected=p.isEmpty?null:(p.any((x)=>x['id'].toString()==selected)?selected:p.first['id'].toString()); error=null; });
  } catch(e){if(mounted)setState(()=>error=e.toString());}
  finally{if(mounted)setState(()=>loading=false);}
 }
 String money(dynamic value){final n=value is num?value.toInt():int.tryParse('$value')??0;return n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(_)=>',')+' ریال';}
 Future<void> submit() async {
  if(GapinoBackend.currentUser==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('ابتدا وارد حساب آنلاین شو.')));return;}
  if(title.text.trim().length<3||description.text.trim().isEmpty||category.text.trim().isEmpty||selected==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('عنوان، توضیحات، دسته‌بندی و بسته را کامل کن.')));return;}
  setState(()=>sending=true);
  try{
   final package=packages.firstWhere((p)=>p['id'].toString()==selected);
   final adId=await AdvertisementService.instance.submitAdvertisement(title:title.text,description:description.text,category:category.text,imageUrl:image.text.trim().isEmpty?null:image.text.trim(),contactDetails:contact.text.trim().isEmpty?null:contact.text.trim());
   try {
    await AdvertisementService.instance.createCampaign(advertisementId:adId,package:package);
   } catch (e) {
    throw StateError('آگهی به‌صورت پیش‌نویس ذخیره شد، اما ساخت کمپین کامل نشد. از بخش آگهی‌های من وضعیت را بررسی کن. جزئیات: $e');
   }
   await AdvertisementService.instance.submitForReview(adId);
   if(!mounted)return;
   title.clear();description.clear();image.clear();contact.clear();
   ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('آگهی برای بررسی مدیر ارسال شد.')));
   await load();
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('ثبت درخواست ناموفق بود: $e')));}
  finally{if(mounted)setState(()=>sending=false);}
 }
 @override void dispose(){title.dispose();description.dispose();category.dispose();image.dispose();contact.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  final accent=Theme.of(context).colorScheme.primary;
  return ListView(padding:const EdgeInsets.only(bottom:20),children:[
  Padding(padding:const EdgeInsets.all(18),child:Text('مرکز تبلیغات گپینو',style:TextStyle(color:accent,fontSize:24,fontWeight:FontWeight.w900))),
  if(loading)const LinearProgressIndicator(),
  if(error!=null)Card(child:Padding(padding:const EdgeInsets.all(14),child:Text(error!))),
  Card(color:_panel,margin:const EdgeInsets.all(12),child:Padding(padding:const EdgeInsets.all(16),child:Column(children:[
   Align(alignment:Alignment.centerRight,child:Text('مشخصات آگهی',style:TextStyle(color:accent,fontWeight:FontWeight.bold))),
   TextField(controller:title,decoration:const InputDecoration(labelText:'عنوان آگهی / کسب‌وکار')),
   TextField(controller:description,maxLines:3,decoration:const InputDecoration(labelText:'توضیحات')),
   TextField(controller:category,decoration:const InputDecoration(labelText:'دسته‌بندی')),
   TextField(
    controller:image,
    keyboardType:TextInputType.url,
    textDirection:TextDirection.ltr,
    onSubmitted:(_)=>setState(() {}),
    decoration:const InputDecoration(
     labelText:'لینک تصویر (اختیاری)',
     hintText:'https://…',
     prefixIcon:Icon(Icons.image_outlined),
    ),
   ),
   if(image.text.trim().startsWith('https://'))
    Padding(
     padding:const EdgeInsets.only(top:12),
     child:ClipRRect(
      borderRadius:BorderRadius.circular(16),
      child:AspectRatio(
       aspectRatio:16/9,
       child:Image.network(
        image.text.trim(),
        fit:BoxFit.cover,
        loadingBuilder:(context,child,progress)=>progress==null?child:
         const ColoredBox(
          color:Color(0xFF120F11),
          child:Center(child:CircularProgressIndicator(strokeWidth:2)),
         ),
        errorBuilder:(context,error,stack)=>const ColoredBox(
         color:Color(0xFF120F11),
         child:Center(child:Text('پیش‌نمایش تصویر در دسترس نیست.',style:TextStyle(color:Colors.white54))),
        ),
       ),
      ),
     ),
    ),
   TextField(controller:contact,decoration:const InputDecoration(labelText:'راه ارتباطی (اختیاری)',prefixIcon:Icon(Icons.contact_phone_outlined))),
  ]))),
  Card(color:_panel,margin:const EdgeInsets.all(12),child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text('بسته‌های فعال سرور',style:TextStyle(color:accent,fontWeight:FontWeight.bold)),
   if(packages.isEmpty)const Text('بسته فعالی موجود نیست.')
   else ...packages.map((p)=>RadioListTile<String>(contentPadding:EdgeInsets.zero,value:p['id'].toString(),groupValue:selected,onChanged:sending?null:(v)=>setState(()=>selected=v),title:Text((p['title']??'بسته تبلیغاتی').toString()),subtitle:Text((p['duration_hours']??'?').toString()+' ساعت • '+money(p['price_irr'])),activeColor:accent)),
   const Text('مدت و قیمت از سرور خوانده می‌شود و در این صفحه قابل تغییر نیست.',style:TextStyle(color:Colors.white54,fontSize:11)),
   const SizedBox(height:12),
   SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:sending||loading||packages.isEmpty?null:submit,icon:sending?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.send),label:Text(sending?'در حال ثبت…':'ارسال برای بررسی مدیر'))),
  ]))),
  Padding(padding:const EdgeInsets.fromLTRB(18,12,18,4),child:Text('آگهی‌های من',style:TextStyle(color:accent,fontWeight:FontWeight.bold))),
  if(ads.isEmpty)const Card(child:Padding(padding:EdgeInsets.all(14),child:Text('هنوز آگهی‌ای ثبت نکرده‌ای.')))
  else ...ads.map((ad)=>Card(
   color:_panel,
   child:Padding(
    padding:const EdgeInsets.all(12),
    child:Column(
     crossAxisAlignment:CrossAxisAlignment.start,
     children:[
      if((ad['image_url']??'').toString().startsWith('https://'))
       ClipRRect(
        borderRadius:BorderRadius.circular(12),
        child:Image.network(
         ad['image_url'].toString(),
         height:132,
         width:double.infinity,
         fit:BoxFit.cover,
         errorBuilder:(context,error,stack)=>const SizedBox.shrink(),
        ),
       ),
      const SizedBox(height:8),
      ListTile(
       contentPadding:EdgeInsets.zero,
       leading:CircleAvatar(
        backgroundColor:accent.withValues(alpha:0.13),
        child:Icon(Icons.campaign_outlined,color:accent),
       ),
       title:Text((ad['title']??'آگهی').toString(),style:const TextStyle(fontWeight:FontWeight.w800)),
       subtitle:Text(
        'وضعیت: '+(ad['status']??'نامشخص').toString()+
        (ad['moderation_note']==null?'':'\n'+ad['moderation_note'].toString()),
       ),
      ),
     ],
    ),
   ),
  )),
  Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:load,icon:const Icon(Icons.refresh),label:const Text('به‌روزرسانی'))),
 ]);
 }
}
