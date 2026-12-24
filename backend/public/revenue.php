<?php
// Revenue endpoints. Included by index.php after authentication ($u is available).
// Server-authoritative game-stage catalog and unlocks.
$gameStageCatalog = [
  'speed_race' => [
    ['stage'=>1,'title'=>'مسیر آموزشی','cost'=>0],
    ['stage'=>2,'title'=>'مسیر شهری','cost'=>100],
    ['stage'=>3,'title'=>'مسیر حرفه‌ای','cost'=>250],
    ['stage'=>4,'title'=>'مسیر قهرمانی','cost'=>500],
  ],
  'mystery_case' => [
    ['stage'=>1,'title'=>'پرونده مقدماتی','cost'=>0],
    ['stage'=>2,'title'=>'پرونده پیشرفته','cost'=>100],
    ['stage'=>3,'title'=>'پرونده تخصصی','cost'=>250],
    ['stage'=>4,'title'=>'پرونده استادانه','cost'=>500],
  ],
];
if ($method === 'GET' && $path === '/v1/game-stages') {
  $pdo=db();
  foreach(array_keys($gameStageCatalog) as $gameCode) {
    $q=$pdo->prepare("INSERT INTO game_stage_unlocks(user_id,game_code,stage_number,coins_paid) VALUES(:u,:g,1,0) ON CONFLICT(user_id,game_code,stage_number) DO NOTHING");
    $q->execute(['u'=>$u['id'],'g'=>$gameCode]);
  }
  $q=$pdo->prepare('SELECT game_code,stage_number,coins_paid,unlocked_at FROM game_stage_unlocks WHERE user_id=:u');
  $q->execute(['u'=>$u['id']]);
  $unlocked=[];
  foreach($q->fetchAll() as $row) $unlocked[$row['game_code']][]=(int)$row['stage_number'];
  out(['catalog'=>$gameStageCatalog,'unlocked'=>$unlocked]);
}
if ($method === 'POST' && preg_match('#^/v1/game-stages/(speed_race|mystery_case)/([1-4])/unlock$#', $path, $m)) {
  $gameCode=$m[1]; $stage=(int)$m[2];
  $stageConfig=$gameStageCatalog[$gameCode][$stage-1];
  $cost=(int)$stageConfig['cost'];
  $pdo=db(); $pdo->beginTransaction();
  try {
    // Serialize concurrent attempts for the same account/game/stage before checking idempotency.
    $lockKey=$u['id'].':'.$gameCode.':'.$stage;
    $pdo->prepare('SELECT pg_advisory_xact_lock(hashtext(:key))')->execute(['key'=>$lockKey]);
    $q=$pdo->prepare('SELECT stage_number FROM game_stage_unlocks WHERE user_id=:u AND game_code=:g AND stage_number=:s FOR UPDATE');
    $q->execute(['u'=>$u['id'],'g'=>$gameCode,'s'=>$stage]);
    if($q->fetch()) { $pdo->commit(); out(['unlocked'=>true,'already_unlocked'=>true,'coins_charged'=>0]); }
    if($stage>1) {
      $q=$pdo->prepare('SELECT 1 FROM game_stage_unlocks WHERE user_id=:u AND game_code=:g AND stage_number=:s FOR UPDATE');
      $q->execute(['u'=>$u['id'],'g'=>$gameCode,'s'=>$stage-1]);
      if(!$q->fetch()) { $pdo->rollBack(); out(['error'=>'ابتدا باید مرحله قبلی را باز کنید.'],409); }
    }
    $pdo->prepare('INSERT INTO coin_wallets(user_id) VALUES(:u) ON CONFLICT(user_id) DO NOTHING')->execute(['u'=>$u['id']]);
    $q=$pdo->prepare('SELECT purchased_balance,bonus_balance FROM coin_wallets WHERE user_id=:u FOR UPDATE');
    $q->execute(['u'=>$u['id']]); $wallet=$q->fetch();
    $total=(int)$wallet['purchased_balance']+(int)$wallet['bonus_balance'];
    if($total<$cost) { $pdo->rollBack(); out(['error'=>'موجودی سکه برای بازکردن این مرحله کافی نیست.','required'=>$cost,'available'=>$total],409); }
    $bonusSpent=min((int)$wallet['bonus_balance'],$cost);
    $purchasedSpent=$cost-$bonusSpent;
    if($cost>0) {
      $q=$pdo->prepare('UPDATE coin_wallets SET purchased_balance=purchased_balance-:p,bonus_balance=bonus_balance-:b,updated_at=NOW() WHERE user_id=:u');
      $q->execute(['p'=>$purchasedSpent,'b'=>$bonusSpent,'u'=>$u['id']]);
    }
    $q=$pdo->prepare('INSERT INTO game_stage_unlocks(user_id,game_code,stage_number,coins_paid) VALUES(:u,:g,:s,:c)');
    $q->execute(['u'=>$u['id'],'g'=>$gameCode,'s'=>$stage,'c'=>$cost]);
    if($cost>0) {
      $q=$pdo->prepare("INSERT INTO coin_transactions(user_id,transaction_type,purchased_delta,bonus_delta,reference_key,description) VALUES(:u,'spend',:p,:b,:ref,:description)");
      $q->execute([
        'u'=>$u['id'],'p'=>-$purchasedSpent,'b'=>-$bonusSpent,
        'ref'=>'stage:'.$gameCode.':'.$stage.':'.$u['id'],
        'description'=>'بازکردن مرحله '.$stage.' بازی '.($gameCode==='speed_race'?'مسابقه سرعت':'پرونده مرموز'),
      ]);
    }
    $pdo->commit();
    out(['unlocked'=>true,'already_unlocked'=>false,'coins_charged'=>$cost]);
  } catch(Throwable $e) {
    if($pdo->inTransaction()) $pdo->rollBack();
    throw $e;
  }
}

// Wallet read APIs. All balances come from server-side wallet tables.
if ($method === 'GET' && $path === '/v1/wallet') {
  $pdo=db();
  $pdo->prepare('INSERT INTO coin_wallets(user_id) VALUES(:u) ON CONFLICT(user_id) DO NOTHING')->execute(['u'=>$u['id']]);
  $q=$pdo->prepare('SELECT purchased_balance,bonus_balance,(purchased_balance+bonus_balance) AS total_balance,updated_at FROM coin_wallets WHERE user_id=:u');
  $q->execute(['u'=>$u['id']]); $wallet=$q->fetch();
  $q=$pdo->query("SELECT setting_value FROM revenue_settings WHERE setting_key='coin_packages'");
  $packages=$q->fetchColumn(); $packages=$packages ? json_decode($packages,true) : [];
  out(['wallet'=>$wallet,'packages'=>$packages ?: []]);
}
if ($method === 'POST' && $path === '/v1/wallet/daily-bonus') {
  $pdo=db();
  $day=gmdate('Y-m-d');
  $reference='daily_bonus:'.$u['id'].':'.$day;
  $pdo->beginTransaction();
  try {
    $pdo->prepare('SELECT pg_advisory_xact_lock(hashtext(:key))')->execute(['key'=>$reference]);
    $q=$pdo->prepare('SELECT id FROM coin_transactions WHERE user_id=:u AND reference_key=:ref');
    $q->execute(['u'=>$u['id'],'ref'=>$reference]);
    if($q->fetch()) {
      $pdo->commit();
      out(['claimed'=>false,'already_claimed'=>true,'coins_awarded'=>0,'day'=>$day]);
    }
    $pdo->prepare('INSERT INTO coin_wallets(user_id) VALUES(:u) ON CONFLICT(user_id) DO NOTHING')->execute(['u'=>$u['id']]);
    $q=$pdo->prepare('UPDATE coin_wallets SET bonus_balance=bonus_balance+10,updated_at=NOW() WHERE user_id=:u');
    $q->execute(['u'=>$u['id']]);
    $q=$pdo->prepare("INSERT INTO coin_transactions(user_id,transaction_type,purchased_delta,bonus_delta,reference_key,description) VALUES(:u,'bonus',0,10,:ref,'پاداش روزانه ورود')");
    $q->execute(['u'=>$u['id'],'ref'=>$reference]);
    $pdo->commit();
    out(['claimed'=>true,'already_claimed'=>false,'coins_awarded'=>10,'day'=>$day]);
  } catch(Throwable $e) {
    if($pdo->inTransaction()) $pdo->rollBack();
    throw $e;
  }
}
if ($method === 'GET' && $path === '/v1/wallet/transactions') {
  $q=db()->prepare('SELECT id,transaction_type,purchased_delta,bonus_delta,reference_key,description,created_at FROM coin_transactions WHERE user_id=:u ORDER BY created_at DESC LIMIT 100');
  $q->execute(['u'=>$u['id']]); out(['transactions'=>$q->fetchAll()]);
}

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
    $b=body(); $prices=$b['ad_prices']??null; $plans=$b['gold_plans']??null; $chatCost=$b['chat_request_coin_cost']??null;
    if(!is_array($prices)||!isset($prices['12'],$prices['24'],$prices['36'])||!is_array($plans)) out(['error'=>'تعرفه‌ها و طرح‌های Gold نامعتبرند'],422);
    foreach(['12','24','36'] as $h) if(!is_numeric($prices[$h])||(int)$prices[$h]<=0) out(['error'=>'تعرفه هر بازه باید بیشتر از صفر باشد'],422);
    foreach($plans as $plan) if(!is_array($plan)||empty($plan['code'])||empty($plan['title'])||!isset($plan['days'],$plan['price'])||(int)$plan['days']<1||(int)$plan['price']<=0) out(['error'=>'طرح Gold باید عنوان، شناسه، مدت و قیمت مثبت داشته باشد'],422);
    if($chatCost!==null && (!is_numeric($chatCost)||(int)$chatCost<0)) out(['error'=>'هزینه درخواست چت باید صفر یا عدد مثبت باشد'],422);
    $coinPackages=$b['coin_packages']??null;
    if($coinPackages!==null) {
      if(!is_array($coinPackages)||count($coinPackages)<1||count($coinPackages)>20) out(['error'=>'بسته‌های سکه نامعتبرند'],422);
      foreach($coinPackages as $pack) if(!is_array($pack)||empty($pack['code'])||empty($pack['title'])||!isset($pack['coins'],$pack['bonus'],$pack['price'])||(int)$pack['coins']<1||(int)$pack['bonus']<0||(int)$pack['price']<=0) out(['error'=>'هر بسته باید شناسه، عنوان، سکه و قیمت مثبت داشته باشد'],422);
    }
    $q=db()->prepare("INSERT INTO revenue_settings(setting_key,setting_value,updated_by) VALUES('ad_prices',CAST(:v AS jsonb),:u) ON CONFLICT(setting_key) DO UPDATE SET setting_value=EXCLUDED.setting_value,updated_by=EXCLUDED.updated_by,updated_at=NOW()");
    $q->execute(['v'=>json_encode(array_map('intval',$prices)),'u'=>$u['id']]);
    $q=db()->prepare("INSERT INTO revenue_settings(setting_key,setting_value,updated_by) VALUES('gold_plans',CAST(:v AS jsonb),:u) ON CONFLICT(setting_key) DO UPDATE SET setting_value=EXCLUDED.setting_value,updated_by=EXCLUDED.updated_by,updated_at=NOW()");
    $q->execute(['v'=>json_encode($plans,JSON_UNESCAPED_UNICODE),'u'=>$u['id']]);
    if($coinPackages!==null) {
      $q=db()->prepare("INSERT INTO revenue_settings(setting_key,setting_value,updated_by) VALUES('coin_packages',CAST(:v AS jsonb),:u) ON CONFLICT(setting_key) DO UPDATE SET setting_value=EXCLUDED.setting_value,updated_by=EXCLUDED.updated_by,updated_at=NOW()");
      $q->execute(['v'=>json_encode($coinPackages,JSON_UNESCAPED_UNICODE),'u'=>$u['id']]);
    }
    if($chatCost!==null) {
      $q=db()->prepare("INSERT INTO revenue_settings(setting_key,setting_value,updated_by) VALUES('chat_request_coin_cost',CAST(:v AS jsonb),:u) ON CONFLICT(setting_key) DO UPDATE SET setting_value=EXCLUDED.setting_value,updated_by=EXCLUDED.updated_by,updated_at=NOW()");
      $q->execute(['v'=>json_encode((int)$chatCost),'u'=>$u['id']]);
    }
    $audit=db()->prepare("INSERT INTO admin_audit_logs(admin_id,action,details) VALUES(:admin,'revenue_prices_updated',CAST(:details AS jsonb))");
    $audit->execute(['admin'=>$u['id'],'details'=>json_encode(['ad_prices'=>array_map('intval',$prices),'gold_plan_count'=>count($plans),'coin_package_count'=>$coinPackages===null?null:count($coinPackages),'chat_request_coin_cost'=>$chatCost===null?null:(int)$chatCost],JSON_UNESCAPED_UNICODE)]);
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
    $audit=db()->prepare("INSERT INTO admin_audit_logs(admin_id,action,target_user_id,details) VALUES(:admin,:action,:target,CAST(:details AS jsonb))");
    $audit->execute([
      'admin'=>$u['id'],'action'=>$m[1]==='ads'?'advertisement_status_changed':'service_status_changed',
      'target'=>null,'details'=>json_encode(['item_id'=>$m[2],'kind'=>$m[1],'new_status'=>$status],JSON_UNESCAPED_UNICODE)
    ]);
    out(['message'=>'وضعیت به‌روزرسانی شد']);
  }
}


// Trust & Safety admin center. Every privileged mutation is recorded for review.
if (str_starts_with($path, '/v1/admin/moderation') || str_starts_with($path, '/v1/admin/users')) {
  if (empty($u['is_admin'])) out(['error'=>'دسترسی مدیر لازم است'],403);

  if ($method==='GET' && $path==='/v1/admin/moderation') {
    $reports=db()->query("
      SELECT r.id,r.reason,r.status,r.created_at,
             r.reporter_id,reporter.display_name AS reporter_name,
             r.target_user_id,target.display_name AS target_name,
             target.phone AS target_phone,r.message_id,
             LEFT(COALESCE(msg.body,''),500) AS message_excerpt,
             msg.sender_id AS message_sender_id
      FROM reports r
      LEFT JOIN users reporter ON reporter.id=r.reporter_id
      LEFT JOIN users target ON target.id=r.target_user_id
      LEFT JOIN messages msg ON msg.id=r.message_id
      ORDER BY CASE WHEN r.status='open' THEN 0 ELSE 1 END,r.created_at DESC
      LIMIT 100
    ")->fetchAll();
    $counts=db()->query("SELECT status,COUNT(*)::int AS count FROM reports GROUP BY status ORDER BY status")->fetchAll();
    out(['reports'=>$reports,'counts'=>$counts]);
  }

  if ($method==='POST' && preg_match('#^/v1/admin/moderation/reports/([0-9a-f-]+)/decision$#i',$path,$m)) {
    $b=body();
    $status=(string)($b['status']??'');
    $blockTarget=($b['block_target']??false)===true;
    if(!in_array($status,['resolved','dismissed'],true)) out(['error'=>'تصمیم گزارش باید رسیدگی‌شده یا ردشده باشد'],422);
    $pdo=db(); $pdo->beginTransaction();
    try {
      $q=$pdo->prepare("SELECT id,target_user_id,status FROM reports WHERE id=:id FOR UPDATE");
      $q->execute(['id'=>$m[1]]); $report=$q->fetch();
      if(!$report) { $pdo->rollBack(); out(['error'=>'گزارش پیدا نشد'],404); }
      $target=$report['target_user_id'];
      if($blockTarget) {
        if(!$target || $target===$u['id']) { $pdo->rollBack(); out(['error'=>'کاربر هدف برای مسدودسازی معتبر نیست'],422); }
        $q=$pdo->prepare("UPDATE users SET is_blocked=TRUE,updated_at=NOW() WHERE id=:id AND is_admin=FALSE");
        $q->execute(['id'=>$target]);
        if($q->rowCount()===0) { $pdo->rollBack(); out(['error'=>'کاربر هدف وجود ندارد یا حساب مدیر قابل مسدودسازی نیست'],409); }
      }
      $q=$pdo->prepare("UPDATE reports SET status=:status WHERE id=:id RETURNING id,status,target_user_id");
      $q->execute(['status'=>$status,'id'=>$m[1]]); $updated=$q->fetch();
      $q=$pdo->prepare("INSERT INTO admin_audit_logs(admin_id,action,target_user_id,report_id,details) VALUES(:admin,:action,:target,:report,CAST(:details AS jsonb))");
      $q->execute([
        'admin'=>$u['id'],'action'=>$blockTarget?'report_'.$status.'_and_block':'report_'.$status,
        'target'=>$target,'report'=>$m[1],
        'details'=>json_encode(['previous_status'=>$report['status'],'new_status'=>$status,'block_target'=>$blockTarget],JSON_UNESCAPED_UNICODE)
      ]);
      $pdo->commit(); out(['report'=>$updated,'message'=>'تصمیم ثبت و در گزارش ممیزی ذخیره شد.']);
    } catch(Throwable $e) { if($pdo->inTransaction()) $pdo->rollBack(); throw $e; }
  }

  if ($method==='GET' && $path==='/v1/admin/users') {
    $q=db()->query("
      SELECT u.id,u.display_name,u.phone,u.is_blocked,u.created_at,
             (SELECT COUNT(*)::int FROM reports r WHERE r.target_user_id=u.id) AS report_count
      FROM users u ORDER BY u.created_at DESC LIMIT 100
    ");
    out(['users'=>$q->fetchAll()]);
  }

  if ($method==='POST' && preg_match('#^/v1/admin/users/([0-9a-f-]+)/status$#i',$path,$m)) {
    $b=body(); $status=(string)($b['status']??'');
    if(!in_array($status,['blocked','active'],true)) out(['error'=>'وضعیت حساب نامعتبر است'],422);
    if($m[1]===$u['id']) out(['error'=>'مدیر نمی‌تواند حساب خودش را از این مسیر مسدود کند'],409);
    $blocked=$status==='blocked';
    $pdo=db(); $pdo->beginTransaction();
    try {
      $q=$pdo->prepare("UPDATE users SET is_blocked=:blocked,updated_at=NOW() WHERE id=:id AND is_admin=FALSE RETURNING id,is_blocked");
      $q->execute(['blocked'=>$blocked,'id'=>$m[1]]); $target=$q->fetch();
      if(!$target) { $pdo->rollBack(); out(['error'=>'کاربر پیدا نشد یا حساب مدیر قابل تغییر نیست'],404); }
      $q=$pdo->prepare("INSERT INTO admin_audit_logs(admin_id,action,target_user_id,details) VALUES(:admin,:action,:target,CAST(:details AS jsonb))");
      $q->execute(['admin'=>$u['id'],'action'=>$blocked?'user_blocked':'user_unblocked','target'=>$m[1],
        'details'=>json_encode(['new_status'=>$status],JSON_UNESCAPED_UNICODE)]);
      $pdo->commit(); out(['user'=>$target,'message'=>'وضعیت حساب تغییر کرد و اقدام ثبت شد.']);
    } catch(Throwable $e) { if($pdo->inTransaction()) $pdo->rollBack(); throw $e; }
  }

  if ($method==='GET' && $path==='/v1/admin/moderation/audit') {
    $q=db()->query("
      SELECT l.id,l.action,l.target_user_id,l.report_id,l.details,l.created_at,
             a.display_name AS admin_name,t.display_name AS target_name
      FROM admin_audit_logs l
      JOIN users a ON a.id=l.admin_id
      LEFT JOIN users t ON t.id=l.target_user_id
      ORDER BY l.created_at DESC LIMIT 100
    ");
    out(['audit_logs'=>$q->fetchAll()]);
  }
}
