<?php
// Revenue endpoints. Included by index.php after authentication ($u is available).
if ($method === 'GET' && $path === '/v1/ads') {
  $q = db()->query("SELECT id,title,description,image_url,duration_hours,price,expires_at FROM advertisements WHERE status='active' AND expires_at>NOW() ORDER BY created_at DESC LIMIT 50");
  out(['ads'=>$q->fetchAll()]);
}
if ($method === 'POST' && $path === '/v1/ads') {
  $b=body(); $title=trim((string)($b['title']??'')); $desc=trim((string)($b['description']??'')); $image=trim((string)($b['image_url']??'')); $hours=(int)($b['duration_hours']??0);
  if($title===''||mb_strlen($title)>120||$desc===''||mb_strlen($desc)>1200||!filter_var($image,FILTER_VALIDATE_URL)||!in_array($hours,[12,24,36],true)) out(['error'=>'عنوان، توضیح، نشانی معتبر تصویر و مدت ۱۲/۲۴/۳۶ ساعت الزامی است'],422);
  $p=db()->prepare("SELECT setting_value->>:h FROM revenue_settings WHERE setting_key='ad_prices'"); $p->execute(['h'=>(string)$hours]); $price=$p->fetchColumn();
  if($price===false || (int)$price<=0) out(['error'=>'تعرفه معتبر تبلیغات هنوز توسط مدیر تعیین نشده است'],503);
  $price=(int)$price;
  $q=db()->prepare("INSERT INTO advertisements(owner_id,title,description,image_url,duration_hours,price) VALUES(:u,:t,:d,:i,:h,:p) RETURNING id,status,price,duration_hours");
  $q->execute(['u'=>$u['id'],'t'=>$title,'d'=>$desc,'i'=>$image,'h'=>$hours,'p'=>$price]);
  $ad=$q->fetch(); db()->prepare("INSERT INTO revenue_orders(user_id,item_type,item_id,amount) VALUES(:u,'advertisement',:id,:p)")->execute(['u'=>$u['id'],'id'=>$ad['id'],'p'=>$price]);
  out(['advertisement'=>$ad,'message'=>'درخواست ثبت شد؛ تا اتصال درگاه پرداخت و تأیید مدیر منتشر نمی‌شود.'],201);
}
if ($method === 'GET' && $path === '/v1/services') {
  $q=db()->query("SELECT id,title,category,description,contact,price_label,created_at FROM service_listings WHERE status='active' ORDER BY created_at DESC LIMIT 100");
  out(['services'=>$q->fetchAll()]);
}
if ($method === 'POST' && $path === '/v1/services') {
  $b=body(); $title=trim((string)($b['title']??'')); $category=trim((string)($b['category']??'')); $desc=trim((string)($b['description']??'')); $contact=trim((string)($b['contact']??''));
  if($title===''||mb_strlen($title)>120||$category===''||mb_strlen($category)>60||$desc===''||mb_strlen($desc)>1600||$contact===''||mb_strlen($contact)>300) out(['error'=>'عنوان، دسته، توضیح و راه تماس معتبر الزامی است'],422);
  $q=db()->prepare("INSERT INTO service_listings(owner_id,title,category,description,contact,price_label) VALUES(:u,:t,:c,:d,:x,:p) RETURNING id,status");
  $q->execute(['u'=>$u['id'],'t'=>$title,'c'=>$category,'d'=>$desc,'x'=>$contact,'p'=>substr((string)($b['price_label']??''),0,80)]);
  out(['service'=>$q->fetch(),'message'=>'خدمت برای بررسی مدیر ثبت شد.'],201);
}
if ($method === 'GET' && $path === '/v1/revenue/plans') {
  $q=db()->query("SELECT setting_value FROM revenue_settings WHERE setting_key='gold_plans'");
  $plans=$q->fetchColumn(); out(['plans'=>$plans ? json_decode($plans,true) : []]);
}
if ($method === 'POST' && $path === '/v1/revenue/checkout') {
  // Deliberately disabled until a real gateway, signed callbacks and reconciliation are configured.
  out(['error'=>'درگاه پرداخت واقعی هنوز پیکربندی نشده است؛ هیچ مبلغی دریافت نشده.'],501);
}
if (str_starts_with($path,'/v1/admin/revenue')) {
  if (empty($u['is_admin'])) out(['error'=>'دسترسی مدیر لازم است'],403);
  if ($method==='GET' && $path==='/v1/admin/revenue') {
    $ads=db()->query("SELECT id,title,owner_id,price,duration_hours,status,created_at FROM advertisements ORDER BY created_at DESC LIMIT 100")->fetchAll();
    $services=db()->query("SELECT id,title,owner_id,category,status,created_at FROM service_listings ORDER BY created_at DESC LIMIT 100")->fetchAll();
    $orders=db()->query("SELECT item_type,status,COUNT(*) AS count,COALESCE(SUM(amount),0) AS total FROM revenue_orders GROUP BY item_type,status ORDER BY item_type,status")->fetchAll();
    $settings=db()->query("SELECT setting_key,setting_value FROM revenue_settings")->fetchAll();
    out(['ads'=>$ads,'services'=>$services,'orders'=>$orders,'settings'=>$settings]);
  }
  if ($method==='POST' && $path==='/v1/admin/revenue/prices') {
    $b=body(); $prices=$b['ad_prices']??null; $plans=$b['gold_plans']??null;
    if(!is_array($prices)||!isset($prices['12'],$prices['24'],$prices['36'])||!is_array($plans)) out(['error'=>'تعرفه‌ها و طرح‌های Gold نامعتبرند'],422);
    foreach(['12','24','36'] as $h) if(!is_numeric($prices[$h])||(int)$prices[$h]<=0) out(['error'=>'تعرفه هر بازه باید بیشتر از صفر باشد'],422);
    foreach($plans as $plan) if(!is_array($plan)||empty($plan['code'])||empty($plan['title'])||!isset($plan['days'],$plan['price'])||(int)$plan['days']<1||(int)$plan['price']<=0) out(['error'=>'طرح Gold باید عنوان، شناسه، مدت و قیمت مثبت داشته باشد'],422);
    $q=db()->prepare("INSERT INTO revenue_settings(setting_key,setting_value,updated_by) VALUES('ad_prices',CAST(:v AS jsonb),:u) ON CONFLICT(setting_key) DO UPDATE SET setting_value=EXCLUDED.setting_value,updated_by=EXCLUDED.updated_by,updated_at=NOW()");
    $q->execute(['v'=>json_encode(array_map('intval',$prices)),'u'=>$u['id']]);
    $q=db()->prepare("INSERT INTO revenue_settings(setting_key,setting_value,updated_by) VALUES('gold_plans',CAST(:v AS jsonb),:u) ON CONFLICT(setting_key) DO UPDATE SET setting_value=EXCLUDED.setting_value,updated_by=EXCLUDED.updated_by,updated_at=NOW()");
    $q->execute(['v'=>json_encode($plans,JSON_UNESCAPED_UNICODE),'u'=>$u['id']]);
    out(['message'=>'تعرفه‌ها ذخیره شدند']);
  }
  if ($method==='POST' && preg_match('#^/v1/admin/revenue/(ads|services)/([0-9a-f-]+)/status$#i',$path,$m)) {
    $b=body(); $status=(string)($b['status']??'');
    $allowed=$m[1]==='ads'?['paid','active','rejected','paused']:['active','rejected','paused'];
    if(!in_array($status,$allowed,true)) out(['error'=>'وضعیت نامعتبر است'],422);
    $pdo=db();
    if($m[1]==='ads' && $status==='paid') {
      $pdo->beginTransaction();
      try {
        $order=$pdo->prepare("UPDATE revenue_orders SET status='paid',paid_at=NOW() WHERE item_type='advertisement' AND item_id=:id AND status='pending'");
        $order->execute(['id'=>$m[2]]);
        if($order->rowCount()===0) { $pdo->rollBack(); out(['error'=>'سفارش پرداخت‌نشده پیدا نشد؛ ابتدا پرداخت را خارج از برنامه بررسی کنید'],409); }
        $ad=$pdo->prepare("UPDATE advertisements SET status='pending_review',updated_at=NOW() WHERE id=:id AND status='pending_payment'");
        $ad->execute(['id'=>$m[2]]);
        if($ad->rowCount()===0) { $pdo->rollBack(); out(['error'=>'آگهی در وضعیت قابل بررسی نیست'],409); }
        $pdo->commit();
      } catch(Throwable $e) { if($pdo->inTransaction()) $pdo->rollBack(); throw $e; }
    } elseif($m[1]==='ads' && $status==='active') {
      $q=$pdo->prepare("UPDATE advertisements a SET status='active',starts_at=NOW(),expires_at=NOW()+(a.duration_hours || ' hours')::interval,updated_at=NOW() WHERE a.id=:id AND a.status='pending_review' AND EXISTS (SELECT 1 FROM revenue_orders o WHERE o.item_type='advertisement' AND o.item_id=a.id AND o.status='paid')");
      $q->execute(['id'=>$m[2]]);
      if($q->rowCount()===0) out(['error'=>'برای انتشار، پرداخت باید قبلاً تأیید شده باشد'],409);
    } else {
      $table=$m[1]==='ads'?'advertisements':'service_listings';
      $q=$pdo->prepare("UPDATE {$table} SET status=:s,updated_at=NOW() WHERE id=:id");
      $q->execute(['s'=>$status,'id'=>$m[2]]);
      if($q->rowCount()===0) out(['error'=>'مورد پیدا نشد یا تغییر نکرد'],404);
    }
    out(['message'=>'وضعیت به‌روزرسانی شد']);
  }
}
