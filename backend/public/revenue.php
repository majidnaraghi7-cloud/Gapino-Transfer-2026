<?php
// Revenue endpoints. Included by index.php after authentication ($u is available).
// Game reward endpoint is intentionally fail-closed until server-verifiable
// game evidence is available. Client-supplied scores are never wallet authority.
if ($method === 'POST' && $path === '/v1/game-rewards') {
  $b=body();
  $game=trim((string)($b['game']??''));
  $resultId=trim((string)($b['result_id']??''));
  $idempotencyKey=trim((string)($_SERVER['HTTP_IDEMPOTENCY_KEY']??''));
  $score=$b['score']??null;
  $completed=$b['completed']??null;
  if (!in_array($game,['speed_race','mystery_case'],true)
      || !preg_match('/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i',$resultId)
      || !hash_equals($resultId,$idempotencyKey)) {
    out(['error'=>'شناسه بازی یا کلید تکرارپذیری معتبر نیست'],422);
  }
  // Reject incomplete or out-of-contract claims before any future verifier
  // or wallet code can observe them. Client values still never authorize credit.
  if ($completed !== true || !is_int($score) || $score < 0 || $score > 100000) {
    out(['error'=>'نتیجه بازی کامل یا امتیاز معتبر نیست'],422);
  }
  out(['error'=>'ثبت پاداش تا زمان تأیید نتیجه بازی در سمت سرور غیرفعال است'],501);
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
  $idempotencyKey=trim((string)($b['idempotency_key']??''));
  if($idempotencyKey!=='' && (strlen($idempotencyKey)>120 || !preg_match('/^[A-Za-z0-9:_-]+$/',$idempotencyKey))) out(['error'=>'شناسهٔ درخواست نامعتبر است'],422);
  if($title===''||mb_strlen($title)>120||$desc===''||mb_strlen($desc)>1200||strlen($image)>2048||!filter_var($image,FILTER_VALIDATE_URL)||!in_array($hours,[12,24,36],true)) out(['error'=>'عنوان، توضیح، نشانی معتبر تصویر و مدت ۱۲/۲۴/۳۶ ساعت الزامی است'],422);
  $imageParts=parse_url($image);
  if(!is_array($imageParts)||strtolower((string)($imageParts['scheme']??''))!=='https'||empty($imageParts['host'])||isset($imageParts['user'])||isset($imageParts['pass'])) out(['error'=>'نشانی تصویر باید HTTPS معتبر باشد'],422);
  $p=db()->prepare("SELECT setting_value->>:h FROM revenue_settings WHERE setting_key='ad_prices'"); $p->execute(['h'=>(string)$hours]); $price=$p->fetchColumn();
  if($price===false || (int)$price<=0) out(['error'=>'تعرفه معتبر تبلیغات هنوز توسط مدیر تعیین نشده است'],503);
  $price=(int)$price;
  $pdo=db(); $pdo->beginTransaction();
  try {
    $q=$pdo->prepare("INSERT INTO advertisements(owner_id,title,description,image_url,duration_hours,price,idempotency_key) VALUES(:u,:t,:d,:i,:h,:p,:k) ON CONFLICT (owner_id,idempotency_key) WHERE idempotency_key IS NOT NULL DO NOTHING RETURNING id,status,price,duration_hours,title,description,image_url");
    $q->execute(['u'=>$u['id'],'t'=>$title,'d'=>$desc,'i'=>$image,'h'=>$hours,'p'=>$price,'k'=>$idempotencyKey===''?null:$idempotencyKey]);
    $ad=$q->fetch();
    $created=true;
    if(!$ad && $idempotencyKey!=='') {
      $q=$pdo->prepare("SELECT id,status,price,duration_hours,title,description,image_url FROM advertisements WHERE owner_id=:u AND idempotency_key=:k FOR UPDATE");
      $q->execute(['u'=>$u['id'],'k'=>$idempotencyKey]);
      $ad=$q->fetch();
      if(!$ad || $ad['title']!==$title || $ad['description']!==$desc || $ad['image_url']!==$image || (int)$ad['duration_hours']!==$hours) {
        $pdo->rollBack();
        out(['error'=>'این شناسهٔ درخواست قبلاً با اطلاعات متفاوت استفاده شده است'],409);
      }
      $created=false;
    } elseif(!$ad) {
      throw new RuntimeException('Advertisement insert did not return a row');
    }
    if($created) {
      $pdo->prepare("INSERT INTO revenue_orders(user_id,item_type,item_id,amount) VALUES(:u,'advertisement',:id,:p)")->execute(['u'=>$u['id'],'id'=>$ad['id'],'p'=>$price]);
    }
    $pdo->commit();
  } catch(Throwable $e) { if($pdo->inTransaction()) $pdo->rollBack(); throw $e; }
  out(['advertisement'=>$ad,'idempotent_replay'=>!$created,'message'=>'درخواست ثبت شد؛ تا اتصال درگاه پرداخت و تأیید مدیر منتشر نمی‌شود.'], $created?201:200);
}
if ($method === 'GET' && $path === '/v1/services') {
  $q=db()->query("SELECT id,title,category,description,contact,price_label,created_at FROM service_listings WHERE status='active' ORDER BY created_at DESC LIMIT 100");
  out(['services'=>$q->fetchAll()]);
}
if ($method === 'POST' && $path === '/v1/services') {
  $b=body(); $title=trim((string)($b['title']??'')); $category=trim((string)($b['category']??'')); $desc=trim((string)($b['description']??'')); $contact=trim((string)($b['contact']??''));
  $price=substr((string)($b['price_label']??''),0,80);
  $idempotencyKey=trim((string)($b['idempotency_key']??''));
  if($idempotencyKey!=='' && (strlen($idempotencyKey)>120 || !preg_match('/^[A-Za-z0-9:_-]+$/',$idempotencyKey))) out(['error'=>'شناسهٔ درخواست نامعتبر است'],422);
  if($title===''||mb_strlen($title)>120||$category===''||mb_strlen($category)>60||$desc===''||mb_strlen($desc)>1600||$contact===''||mb_strlen($contact)>300) out(['error'=>'عنوان، دسته، توضیح و راه تماس معتبر الزامی است'],422);
  $pdo=db(); $pdo->beginTransaction();
  try {
    $q=$pdo->prepare("INSERT INTO service_listings(owner_id,title,category,description,contact,price_label,idempotency_key) VALUES(:u,:t,:c,:d,:x,:p,:k) ON CONFLICT (owner_id,idempotency_key) WHERE idempotency_key IS NOT NULL DO NOTHING RETURNING id,status,title,category,description,contact,price_label");
    $q->execute(['u'=>$u['id'],'t'=>$title,'c'=>$category,'d'=>$desc,'x'=>$contact,'p'=>$price,'k'=>$idempotencyKey===''?null:$idempotencyKey]);
    $service=$q->fetch();
    $created=true;
    if(!$service && $idempotencyKey!=='') {
      $q=$pdo->prepare("SELECT id,status,title,category,description,contact,price_label FROM service_listings WHERE owner_id=:u AND idempotency_key=:k FOR UPDATE");
      $q->execute(['u'=>$u['id'],'k'=>$idempotencyKey]);
      $service=$q->fetch();
      if(!$service || $service['title']!==$title || $service['category']!==$category || $service['description']!==$desc || $service['contact']!==$contact || $service['price_label']!==$price) {
        $pdo->rollBack();
        out(['error'=>'این شناسهٔ درخواست قبلاً با اطلاعات متفاوت استفاده شده است'],409);
      }
      $created=false;
    } elseif(!$service) {
      throw new RuntimeException('Service listing insert did not return a row');
    }
    $pdo->commit();
  } catch(Throwable $e) { if($pdo->inTransaction()) $pdo->rollBack(); throw $e; }
  out(['service'=>$service,'idempotent_replay'=>!$created,'message'=>'خدمت برای بررسی مدیر ثبت شد.'], $created?201:200);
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
    $ads=db()->query("SELECT a.id,a.title,a.owner_id,a.price,a.duration_hours,a.status,a.created_at,COALESCE((SELECT o.status FROM revenue_orders o WHERE o.item_type='advertisement' AND o.item_id=a.id ORDER BY o.created_at DESC LIMIT 1),'unavailable') AS payment_status FROM advertisements a ORDER BY a.created_at DESC LIMIT 100")->fetchAll();
    $services=db()->query("SELECT id,title,owner_id,category,description,contact,price_label,status,created_at FROM service_listings ORDER BY created_at DESC LIMIT 100")->fetchAll();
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
        $pdo=db(); $pdo->beginTransaction();
    try {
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
  
      $pdo->commit();
    } catch(Throwable $e) { if($pdo->inTransaction()) $pdo->rollBack(); throw $e; }
    out(['message'=>'تعرفه‌ها ذخیره شدند']);
  }
  if ($method==='POST' && preg_match('#^/v1/admin/revenue/(ads|services)/([0-9a-f-]+)/status$#i',$path,$m)) {
    $b=body(); $status=(string)($b['status']??'');
    if($m[1]==='ads' && $status==='paid') {
      out(['error'=>'تأیید پرداخت فقط از طریق callback امضاشده درگاه مجاز است.'],403);
    }
    if(!in_array($status,['active','rejected','paused'],true)) out(['error'=>'وضعیت نامعتبر است'],422);

    // Lock the listing and validate its current state before allowing a transition.
    // This prevents stale admin screens from reviving rejected listings or
    // overwriting a newer moderation decision.
    $table=$m[1]==='ads'?'advertisements':'service_listings';
    $pdo=db(); $pdo->beginTransaction();
    try {
      $currentQuery=$pdo->prepare("SELECT id,owner_id,status FROM {$table} WHERE id=:id FOR UPDATE");
      $currentQuery->execute(['id'=>$m[2]]);
      $current=$currentQuery->fetch();
      if(!$current) { $pdo->rollBack(); out(['error'=>'مورد موردنظر پیدا نشد'],404); }
      $currentStatus=(string)$current['status'];
      $transitions=$m[1]==='ads'
        ? ['pending_review'=>['active','rejected'],'active'=>['paused','rejected'],'paused'=>['active','rejected']]
        : ['pending_review'=>['active','rejected'],'active'=>['paused','rejected'],'paused'=>['active','rejected']];
      if(!in_array($status,$transitions[$currentStatus]??[],true)) {
        $pdo->rollBack();
        out(['error'=>'این تغییر وضعیت با وضعیت فعلی مورد سازگار نیست؛ فهرست را تازه‌سازی کنید.'],409);
      }

      if($m[1]==='ads' && $status==='active') {
        $paidQuery=$pdo->prepare("SELECT 1 FROM revenue_orders WHERE item_type='advertisement' AND item_id=:id AND status='paid' LIMIT 1");
        $paidQuery->execute(['id'=>$m[2]]);
        if(!$paidQuery->fetchColumn()) {
          $pdo->rollBack();
          out(['error'=>'برای انتشار، پرداخت باید قبلاً تأیید شده باشد'],409);
        }
        $update=$pdo->prepare("UPDATE advertisements SET status='active',starts_at=NOW(),expires_at=NOW()+(duration_hours || ' hours')::interval,updated_at=NOW() WHERE id=:id");
        $update->execute(['id'=>$m[2]]);
      } else {
        $update=$pdo->prepare("UPDATE {$table} SET status=:s,updated_at=NOW() WHERE id=:id");
        $update->execute(['s'=>$status,'id'=>$m[2]]);
      }
      if($update->rowCount()===0) {
        $pdo->rollBack();
        out(['error'=>'وضعیت مورد تغییر نکرد؛ دوباره تازه‌سازی کنید'],409);
      }

      $audit=$pdo->prepare("INSERT INTO admin_audit_logs(admin_id,action,target_user_id,details) VALUES(:admin,:action,:target,CAST(:details AS jsonb))");
      $audit->execute([
        'admin'=>$u['id'],'action'=>$m[1]==='ads'?'advertisement_status_changed':'service_status_changed',
        'target'=>$current['owner_id'],'details'=>json_encode([
          'item_id'=>$m[2],'kind'=>$m[1],'previous_status'=>$currentStatus,'new_status'=>$status
        ],JSON_UNESCAPED_UNICODE)
      ]);
      $pdo->commit();
    } catch(Throwable $e) { if($pdo->inTransaction()) $pdo->rollBack(); throw $e; }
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
      // A report may be decided only once; the row lock serializes concurrent decisions.
      if($report['status']!=='open') { $pdo->rollBack(); out(['error'=>'این گزارش قبلاً تعیین تکلیف شده است'],409); }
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
