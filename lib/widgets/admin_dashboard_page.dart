import 'package:flutter/material.dart';
import '../services/admin_service.dart';
const _gold=Color(0xFFD6AD55),_panel=Color(0xFF1A1416);
class AdminDashboardPage extends StatefulWidget {
 const AdminDashboardPage({super.key});
 @override State<AdminDashboardPage> createState()=>_AdminDashboardPageState();
}
class _AdminDashboardPageState extends State<AdminDashboardPage>{
 Map<String,dynamic>? summary;
 List<Map<String,dynamic>> ads=[];
 String? error;
 bool loading=true,busy=false;
 @override void initState(){super.initState();load();}
 Future<void> load()async{
  setState(()=>loading=true);
  try{
   final d=await AdminService.instance.dashboard();
   final a=await AdminService.instance.pendingAdvertisements();
   if(mounted)setState(() { summary=d; ads=a; error=null; });
  }catch(e){if(mounted)setState(()=>error=e.toString());}
  finally{if(mounted)setState(()=>loading=false);}
 }
 Future<void> review(Map<String,dynamic> ad,String decision)async{
  String? note;
  if(decision=='reject'){
   final ctl=TextEditingController();
   note=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:const Text('دلیل رد آگهی'),content:TextField(controller:ctl,maxLines:3,decoration:const InputDecoration(hintText:'دلیل را وارد کن')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('انصراف')),FilledButton(onPressed:()=>Navigator.pop(ctx,ctl.text.trim()),child:const Text('ثبت'))]));
   ctl.dispose();if(note==null||note.trim().isEmpty)return;
  }
  setState(()=>busy=true);
  try{await AdminService.instance.reviewAdvertisement(advertisementId:ad['id'].toString(),decision:decision,note:note);await load();}
  catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('عملیات انجام نشد: $e')));}
  finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.only(bottom:20),children:[
  const Padding(padding:EdgeInsets.all(18),child:Text('پنل مدیریت گپینو',style:TextStyle(color:_gold,fontSize:24,fontWeight:FontWeight.w900))),
  if(loading)const LinearProgressIndicator(),
  if(error!=null)Card(color:_panel,child:Padding(padding:const EdgeInsets.all(14),child:Text('دسترسی پنل یا دریافت اطلاعات ممکن نشد: '+error!))),
  if(summary!=null)Card(color:_panel,margin:const EdgeInsets.all(12),child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   const Text('خلاصه فروشگاه',style:TextStyle(color:_gold,fontWeight:FontWeight.bold)),
   Text('سفارش‌های در انتظار: '+(((summary!['summary'] as Map?)?['pending_orders'])??0).toString()),
   Text('سفارش‌های پرداخت‌شده: '+(((summary!['summary'] as Map?)?['paid_orders'])??0).toString()),
   Text('هدایا: '+(((summary!['summary'] as Map?)?['total_gifts'])??0).toString()),
  ]))),
  const Padding(padding:EdgeInsets.fromLTRB(18,12,18,4),child:Text('درخواست‌های آگهی',style:TextStyle(color:_gold,fontWeight:FontWeight.bold))),
  if(!loading&&ads.isEmpty)const Card(child:Padding(padding:EdgeInsets.all(14),child:Text('آگهی در انتظار بررسی وجود ندارد.'))),
  ...ads.map((ad)=>Card(color:_panel,margin:const EdgeInsets.all(12),child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text((ad['title']??'آگهی').toString(),style:const TextStyle(color:_gold,fontWeight:FontWeight.bold)),
   Text((ad['category']??'').toString()),Text((ad['description']??'').toString()),
   if((ad['image_url']??'').toString().startsWith('https://'))
    Padding(
     padding:const EdgeInsets.only(top:10,bottom:10),
     child:ClipRRect(
      borderRadius:BorderRadius.circular(14),
      child:AspectRatio(
       aspectRatio:16/9,
       child:Image.network(
        ad['image_url'].toString(),
        width:double.infinity,
        fit:BoxFit.cover,
        loadingBuilder:(context,child,progress)=>progress==null?child:
         const ColoredBox(
          color:Color(0xFF120F11),
          child:Center(child:CircularProgressIndicator(strokeWidth:2)),
         ),
        errorBuilder:(context,error,stack)=>const ColoredBox(
         color:Color(0xFF120F11),
         child:Center(child:Text('تصویر آگهی در دسترس نیست.',style:TextStyle(color:Colors.white54))),
        ),
       ),
      ),
     ),
    ),
   Wrap(spacing:8,children:[FilledButton(onPressed:busy?null:()=>review(ad,'approve'),child:const Text('تأیید')),OutlinedButton(onPressed:busy?null:()=>review(ad,'reject'),child:const Text('رد آگهی'))]),
  ])))),
  Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:load,icon:const Icon(Icons.refresh),label:const Text('به‌روزرسانی پنل'))),
 ]);
}
