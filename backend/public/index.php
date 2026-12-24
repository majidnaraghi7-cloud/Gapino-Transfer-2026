<?php
declare(strict_types=1);
require dirname(__DIR__) . '/vendor/autoload.php';
use Dotenv\Dotenv;
use Firebase\JWT\JWT;
use Firebase\JWT\Key;

$base = dirname(__DIR__);
if (file_exists($base.'/.env')) Dotenv::createImmutable($base)->safeLoad();
header('Content-Type: application/json; charset=utf-8');
$requestOrigin = trim((string)($_SERVER['HTTP_ORIGIN'] ?? ''));
$allowedOrigins = array_values(array_filter(array_map(
    'trim',
    explode(',', (string)($_ENV['CORS_ORIGIN'] ?? ''))
)));
$isLocal = (($_ENV['APP_ENV'] ?? 'production') === 'local');
// Native clients do not need CORS. In production, browser access is granted
// only to exact origins configured by the operator; never fall back to '*'.
if ($isLocal && $allowedOrigins === []) {
    header('Access-Control-Allow-Origin: *');
} elseif ($requestOrigin !== '' && in_array($requestOrigin, $allowedOrigins, true)) {
    header('Access-Control-Allow-Origin: ' . $requestOrigin);
    header('Vary: Origin');
}
header('Access-Control-Allow-Headers: Authorization, Content-Type, Idempotency-Key');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') { http_response_code(204); exit; }
function out(array $data, int $status=200): never { http_response_code($status); echo json_encode($data, JSON_UNESCAPED_UNICODE|JSON_UNESCAPED_SLASHES); exit; }
function body(): array { $v=json_decode(file_get_contents('php://input'),true); return is_array($v)?$v:[]; }
function db(): PDO {
 static $pdo=null; if ($pdo) return $pdo;
 $dsn=sprintf('pgsql:host=%s;port=%s;dbname=%s',$_ENV['DB_HOST']??'127.0.0.1',$_ENV['DB_PORT']??'5432',$_ENV['DB_NAME']??'gapino');
 $pdo=new PDO($dsn,$_ENV['DB_USER']??'gapino',$_ENV['DB_PASSWORD']??'', [PDO::ATTR_ERRMODE=>PDO::ERRMODE_EXCEPTION,PDO::ATTR_DEFAULT_FETCH_MODE=>PDO::FETCH_ASSOC]); return $pdo;
}
function pgBool(mixed $value): bool { return $value === true || in_array(strtolower((string)$value), ['1','t','true','yes','on'], true); }
function groupBenefitSnapshot(PDO $pdo, string $groupId): array {
 $q=$pdo->prepare("SELECT owner.user_id AS owner_id,
   EXISTS(SELECT 1 FROM subscriptions s WHERE s.user_id=owner.user_id AND LOWER(s.plan) LIKE 'gold%' AND s.status='active' AND (s.starts_at IS NULL OR s.starts_at<=NOW()) AND (s.ends_at IS NULL OR s.ends_at>=NOW())) AS owner_is_gold,
   COUNT(DISTINCT CASE WHEN activity.sender_id IS NOT NULL THEN member.user_id END)::int AS active_member_count
   FROM rooms r
   JOIN room_members owner ON owner.room_id=r.id AND owner.role='owner'
   LEFT JOIN room_members member ON member.room_id=r.id
   LEFT JOIN messages activity ON activity.room_id=r.id AND activity.sender_id=member.user_id AND activity.created_at>=NOW()-INTERVAL '30 days'
   WHERE r.id=:room AND r.is_public=FALSE
   GROUP BY owner.user_id");
 $q->execute(['room'=>$groupId]); $row=$q->fetch();
 if(!$row) out(['error'=>'گروه پیدا نشد'],404);
 $isGold=pgBool($row['owner_is_gold']); $active=(int)$row['active_member_count'];
 $qualified=$isGold && $active>=100;
 // Qualification is refreshed here; loss-of-qualification timing is owned by the
 // scheduled CLI evaluator so ordinary API traffic cannot start the grace clock late.
 if($qualified) {
  $q=$pdo->prepare("INSERT INTO group_benefit_state(room_id,last_qualified_at,grace_until,updated_at)
    VALUES(:r,NOW(),NULL,NOW())
    ON CONFLICT(room_id) DO UPDATE SET last_qualified_at=NOW(),grace_until=NULL,updated_at=NOW()");
  $q->execute(['r'=>$groupId]);
 }
 $q=$pdo->prepare('SELECT last_qualified_at,grace_until FROM group_benefit_state WHERE room_id=:r');
 $q->execute(['r'=>$groupId]); $state=$q->fetch() ?: [];
 $graceUntil=$state['grace_until']??null;
 $inGrace=$graceUntil!==null && strtotime((string)$graceUntil)>time();
 return [
  'owner_is_gold'=>$isGold,
  'active_member_count'=>$active,
  'required_active_members'=>100,
  'activity_window_days'=>30,
  'benefit_status'=>$qualified?'eligible':($inGrace?'grace':'not_qualified'),
  'benefit_eligible'=>$qualified || $inGrace,
  'grace_until'=>$graceUntil,
 ];
}
function tokenFor(array $u): string { $secret=$_ENV['JWT_SECRET']??''; if(strlen($secret)<32) out(['error'=>'Server JWT secret is not configured'],500); return JWT::encode(['sub'=>$u['id'],'iat'=>time(),'exp'=>time()+60*60*24*7],$secret,'HS256'); }
function auth(): array {
 $h=$_SERVER['HTTP_AUTHORIZATION']??''; if(!preg_match('/Bearer\s+(.+)/i',$h,$m)) out(['error'=>'Authentication required'],401);
 try { $c=(array)JWT::decode($m[1],new Key($_ENV['JWT_SECRET']??'invalid', 'HS256')); }
 catch(Throwable $e) { out(['error'=>'Invalid or expired token'],401); }
 $q=db()->prepare('SELECT id,phone,display_name,avatar_url,bio,is_admin,is_blocked FROM users WHERE id=:id'); $q->execute(['id'=>$c['sub']??'']); $u=$q->fetch();
 if(!$u || pgBool($u['is_blocked'])) out(['error'=>'Account unavailable'],403); $u['is_admin']=pgBool($u['is_admin']); return $u;
}
$method=$_SERVER['REQUEST_METHOD']; $path=parse_url($_SERVER['REQUEST_URI'],PHP_URL_PATH);
try {
 if($method==='GET' && $path==='/health') out(['ok'=>true,'service'=>'gapino-api']);
 if($method==='GET' && $path==='/v1/ads') {
  $q=db()->query("SELECT id,title,description,image_url,duration_hours,price,expires_at FROM advertisements WHERE status='active' AND expires_at>NOW() ORDER BY created_at DESC LIMIT 50");
  out(['ads'=>$q->fetchAll()]);
 }
 if($method==='GET' && $path==='/v1/services') {
  $q=db()->query("SELECT id,title,category,description,contact,price_label,created_at FROM service_listings WHERE status='active' ORDER BY created_at DESC LIMIT 100");
  out(['services'=>$q->fetchAll()]);
 }
 if($method==='GET' && $path==='/v1/revenue/plans') {
  $q=db()->query("SELECT setting_value FROM revenue_settings WHERE setting_key='gold_plans'");
  $plans=$q->fetchColumn(); out(['plans'=>$plans ? json_decode($plans,true) : []]);
 }
 if($method==='POST' && $path==='/v1/auth/request-otp') {
  $b=body(); $phone=trim((string)($b['phone']??'')); if(!preg_match('/^\+?[0-9]{10,15}$/',$phone)) out(['error'=>'Invalid phone number'],422);
  $isLocal=(($_ENV['APP_ENV']??'production')==='local');
  // Never create a usable OTP if production SMS delivery is not configured.
  $smsUrl=trim((string)($_ENV['SMS_PROVIDER_URL']??''));
  $smsParts=$smsUrl!==''?parse_url($smsUrl):false;
  if(!$isLocal && (
    empty($_ENV['SMS_PROVIDER_TOKEN']) ||
    !is_array($smsParts) ||
    strtolower((string)($smsParts['scheme']??''))!=='https' ||
    empty($smsParts['host']) ||
    isset($smsParts['user']) ||
    isset($smsParts['pass'])
  )) out(['error'=>'SMS provider must be configured with a valid HTTPS endpoint and token'],503);
  $pdo=db(); $pdo->beginTransaction();
  try {
   // Serialize requests per phone so concurrent calls cannot bypass the 3-per-15-minute limit.
   $pdo->prepare('SELECT pg_advisory_xact_lock(hashtext(:phone))')->execute(['phone'=>$phone]);
   $recent=$pdo->prepare("SELECT COUNT(*) FROM otp_codes WHERE phone=:p AND created_at>NOW()-INTERVAL '15 minutes'");
   $recent->execute(['p'=>$phone]);
   if((int)$recent->fetchColumn()>=3) { $pdo->rollBack(); out(['error'=>'Too many code requests. Try again later.'],429); }
   $code=(string)random_int(100000,999999); $ttl=max(60,(int)($_ENV['OTP_TTL_SECONDS']??300));
   $insert=$pdo->prepare('INSERT INTO otp_codes(phone,code_hash,expires_at) VALUES(:p,:h,NOW()+(:ttl || \' seconds\')::interval) RETURNING id');
   $insert->execute(['p'=>$phone,'h'=>password_hash($code,PASSWORD_DEFAULT),'ttl'=>$ttl]);
   $otpId=$insert->fetchColumn(); $pdo->commit();
  } catch(Throwable $e) { if($pdo->inTransaction()) $pdo->rollBack(); throw $e; }
  if($isLocal) out(['message'=>'Local development OTP created','debug_code'=>$code]);
  $ch=curl_init($smsUrl);
  if($ch===false) {
   db()->prepare('UPDATE otp_codes SET consumed_at=NOW() WHERE id=:id AND consumed_at IS NULL')->execute(['id'=>$otpId]);
   out(['error'=>'SMS provider connection could not be initialized'],502);
  }
  curl_setopt_array($ch,[
   CURLOPT_POST=>true,
   CURLOPT_RETURNTRANSFER=>true,
   CURLOPT_CONNECTTIMEOUT=>5,
   CURLOPT_TIMEOUT=>15,
   CURLOPT_PROTOCOLS=>CURLPROTO_HTTPS,
   CURLOPT_HTTPHEADER=>['Authorization: Bearer '.$_ENV['SMS_PROVIDER_TOKEN'],'Content-Type: application/json'],
   CURLOPT_POSTFIELDS=>json_encode(['to'=>$phone,'code'=>$code,'sender'=>$_ENV['SMS_SENDER']??''])
  ]);
  $res=curl_exec($ch); $status=(int)curl_getinfo($ch,CURLINFO_HTTP_CODE); curl_close($ch);
  if($res===false || $status>=300) {
   db()->prepare('UPDATE otp_codes SET consumed_at=NOW() WHERE id=:id AND consumed_at IS NULL')->execute(['id'=>$otpId]);
   out(['error'=>'SMS delivery failed'],502);
  }
  out(['message'=>'Verification code sent']);
 }
 if($method==='POST' && $path==='/v1/auth/verify-otp') {
  $b=body(); $phone=trim((string)($b['phone']??'')); $code=(string)($b['code']??'');
  if(!preg_match('/^\+?[0-9]{10,15}$/',$phone) || !preg_match('/^[0-9]{6}$/',$code)) {
   out(['error'=>'Invalid phone number or verification code format'],422);
  }
  $pdo=db(); $pdo->beginTransaction();
  try {
   // Serialize verification per phone to prevent parallel attempts or OTP replay.
   $pdo->prepare('SELECT pg_advisory_xact_lock(hashtext(:phone))')->execute(['phone'=>$phone]);
   $q=$pdo->prepare('SELECT * FROM otp_codes WHERE phone=:p AND consumed_at IS NULL AND expires_at>NOW() ORDER BY id DESC LIMIT 1 FOR UPDATE');
   $q->execute(['p'=>$phone]); $otp=$q->fetch();
   if(!$otp || (int)$otp['attempts']>=5 || !password_verify($code,$otp['code_hash'])) {
    if($otp) $pdo->prepare('UPDATE otp_codes SET attempts=attempts+1, consumed_at=CASE WHEN attempts+1>=5 THEN NOW() ELSE consumed_at END WHERE id=:id')->execute(['id'=>$otp['id']]);
    $pdo->commit();
    out(['error'=>'Invalid or expired verification code'],422);
   }
   $pdo->prepare('UPDATE otp_codes SET consumed_at=NOW() WHERE id=:id AND consumed_at IS NULL')->execute(['id'=>$otp['id']]);
   $q=$pdo->prepare('INSERT INTO users(phone) VALUES(:p) ON CONFLICT(phone) DO UPDATE SET updated_at=NOW() RETURNING id,phone,display_name,is_admin,is_blocked');
   $q->execute(['p'=>$phone]); $u=$q->fetch();
   $pdo->commit();
  } catch(Throwable $e) { if($pdo->inTransaction()) $pdo->rollBack(); throw $e; }
  if(pgBool($u['is_blocked'])) out(['error'=>'Account blocked'],403);
  $u['is_admin']=pgBool($u['is_admin']);
  out(['token'=>tokenFor($u),'user'=>$u]);
 }
 $u=auth();
 if($method==='GET' && $path==='/v1/me') out(['user'=>$u]);
 if($method==='POST' && $path==='/v1/me/profile') {
  $b=body();
  foreach(['display_name','bio','avatar_url'] as $field) {
   if(!array_key_exists($field,$b) || !is_string($b[$field])) out(['error'=>'Invalid profile fields'],422);
  }
  $displayName=trim($b['display_name']);
  $bio=trim($b['bio']);
  $avatarUrl=trim($b['avatar_url']);
  if(mb_strlen($displayName)>80) out(['error'=>'Display name must be 80 characters or fewer'],422);
  if(mb_strlen($bio)>300) out(['error'=>'Bio must be 300 characters or fewer'],422);
  if(mb_strlen($avatarUrl)>2048) out(['error'=>'Avatar URL is too long'],422);
  if($avatarUrl!=='') {
   $parts=parse_url($avatarUrl);
   if(!is_array($parts) || strtolower((string)($parts['scheme']??''))!=='https' || empty($parts['host']) || isset($parts['user']) || isset($parts['pass'])) {
    out(['error'=>'Avatar URL must be a valid HTTPS URL'],422);
   }
  }
  $q=db()->prepare('UPDATE users SET display_name=:name,bio=:bio,avatar_url=:avatar,updated_at=NOW() WHERE id=:id RETURNING id,phone,display_name,avatar_url,bio,is_admin,is_blocked');
  $q->execute([
   'name'=>$displayName===''?null:$displayName,
   'bio'=>$bio===''?null:$bio,
   'avatar'=>$avatarUrl===''?null:$avatarUrl,
   'id'=>$u['id'],
  ]);
  $updated=$q->fetch();
  $updated['is_admin']=pgBool($updated['is_admin']);
  $updated['is_blocked']=pgBool($updated['is_blocked']);
  out(['user'=>$updated]);
 }
 if($method==='POST' && $path==='/v1/rooms') { $b=body(); $title=trim((string)($b['title']??'')); if($title===''||mb_strlen($title)>100) out(['error'=>'Room title required (max 100)'],422); $q=db()->prepare('INSERT INTO rooms(title,description,created_by) VALUES(:t,:d,:u) RETURNING *'); $q->execute(['t'=>$title,'d'=>substr((string)($b['description']??''),0,500),'u'=>$u['id']]); out(['room'=>$q->fetch()],201); }
 if($method==='GET' && $path==='/v1/rooms') {
  $q=db()->prepare("SELECT r.id,r.title,r.description,r.created_at FROM rooms r
    WHERE r.is_public=TRUE OR EXISTS(SELECT 1 FROM room_members rm WHERE rm.room_id=r.id AND rm.user_id=:u)
    ORDER BY r.created_at DESC LIMIT 100");
  $q->execute(['u'=>$u['id']]); out(['rooms'=>$q->fetchAll()]);
 }
 if($method==='GET' && $path==='/v1/groups') {
  $pdo=db();
  $q=$pdo->prepare("SELECT r.id,r.title,r.description,r.created_at,rm.role,
    (SELECT COUNT(*) FROM room_members m WHERE m.room_id=r.id)::int AS member_count
    FROM rooms r JOIN room_members rm ON rm.room_id=r.id AND rm.user_id=:u
    WHERE r.is_public=FALSE ORDER BY r.created_at DESC LIMIT 100");
  $q->execute(['u'=>$u['id']]); $groups=$q->fetchAll();
  foreach($groups as &$group) {
   $benefit=groupBenefitSnapshot($pdo,(string)$group['id']);
   $group=array_merge($group,$benefit);
  }
  unset($group);
  out(['groups'=>$groups]);
 }
 if($method==='POST' && $path==='/v1/groups') {
  $b=body(); $title=trim((string)($b['title']??'')); $description=trim((string)($b['description']??''));
  if($title==='' || mb_strlen($title)>100 || mb_strlen($description)>500) out(['error'=>'نام گروه الزامی است و توضیحات نباید بیش از ۵۰۰ نویسه باشد'],422);
  $pdo=db(); $pdo->beginTransaction();
  $q=$pdo->prepare('INSERT INTO rooms(title,description,created_by,is_public) VALUES(:t,:d,:u,FALSE) RETURNING id,title,description,created_at');
  $q->execute(['t'=>$title,'d'=>$description,'u'=>$u['id']]); $group=$q->fetch();
  $pdo->prepare("INSERT INTO room_members(room_id,user_id,role) VALUES(:r,:u,'owner')")->execute(['r'=>$group['id'],'u'=>$u['id']]);
  $pdo->commit(); out(['group'=>$group,'role'=>'owner','member_count'=>1],201);
 }
 if($method==='POST' && preg_match('#^/v1/groups/([0-9a-f-]+)/members/([0-9a-f-]+)/role$#i',$path,$m)) {
  $groupId=$m[1]; $targetId=$m[2]; $role=trim((string)(body()['role']??''));
  if(!in_array($role,['admin','member'],true)) out(['error'=>'نقش انتخاب‌شده معتبر نیست'],422);
  $pdo=db(); $pdo->beginTransaction();
  $q=$pdo->prepare("SELECT role FROM room_members WHERE room_id=:r AND user_id=:u FOR UPDATE");
  $q->execute(['r'=>$groupId,'u'=>$u['id']]); $actor=$q->fetch();
  if(!$actor || $actor['role']!=='owner') { $pdo->rollBack(); out(['error'=>'فقط مالک گروه می‌تواند نقش مدیران را تغییر دهد'],403); }
  $q=$pdo->prepare("UPDATE room_members SET role=:role WHERE room_id=:r AND user_id=:target AND role<>'owner' RETURNING user_id");
  $q->execute(['role'=>$role,'r'=>$groupId,'target'=>$targetId]);
  if(!$q->fetch()) { $pdo->rollBack(); out(['error'=>'عضو موردنظر پیدا نشد یا مالک گروه است'],404); }
  $pdo->commit(); out(['updated'=>true,'role'=>$role]);
 }
 if($method==='POST' && preg_match('#^/v1/groups/([0-9a-f-]+)/members/([0-9a-f-]+)/remove$#i',$path,$m)) {
  $groupId=$m[1]; $targetId=$m[2]; $pdo=db(); $pdo->beginTransaction();
  $q=$pdo->prepare("SELECT role FROM room_members WHERE room_id=:r AND user_id=:u FOR UPDATE");
  $q->execute(['r'=>$groupId,'u'=>$u['id']]); $actor=$q->fetch();
  if(!$actor || !in_array($actor['role'],['owner','admin'],true)) { $pdo->rollBack(); out(['error'=>'اجازه حذف عضو را ندارید'],403); }
  $q=$pdo->prepare("SELECT role FROM room_members WHERE room_id=:r AND user_id=:u FOR UPDATE");
  $q->execute(['r'=>$groupId,'u'=>$targetId]); $target=$q->fetch();
  if(!$target) { $pdo->rollBack(); out(['error'=>'عضو موردنظر پیدا نشد'],404); }
  if($target['role']==='owner' || ($actor['role']==='admin' && $target['role']!=='member')) { $pdo->rollBack(); out(['error'=>'مدیر فقط می‌تواند اعضای عادی را حذف کند؛ مالک اختیار کامل‌تری دارد'],403); }
  $q=$pdo->prepare('DELETE FROM room_members WHERE room_id=:r AND user_id=:u');
  $q->execute(['r'=>$groupId,'u'=>$targetId]); $pdo->commit(); out(['removed'=>true]);
 }
 if($method==='POST' && preg_match('#^/v1/groups/([0-9a-f-]+)/leave$#i',$path,$m)) {
  $groupId=$m[1]; $pdo=db(); $pdo->beginTransaction();
  $q=$pdo->prepare('SELECT role FROM room_members WHERE room_id=:r AND user_id=:u FOR UPDATE');
  $q->execute(['r'=>$groupId,'u'=>$u['id']]); $membership=$q->fetch();
  if(!$membership) { $pdo->rollBack(); out(['error'=>'شما عضو این گروه نیستید'],404); }
  if($membership['role']==='owner') { $pdo->rollBack(); out(['error'=>'مالک گروه پیش از خروج باید مالکیت را به عضو دیگری منتقل کند'],409); }
  $pdo->prepare('DELETE FROM room_members WHERE room_id=:r AND user_id=:u')->execute(['r'=>$groupId,'u'=>$u['id']]);
  $pdo->commit(); out(['left'=>true]);
 }
 if($method==='POST' && preg_match('#^/v1/groups/([0-9a-f-]+)/transfer-owner$#i',$path,$m)) {
  $groupId=$m[1]; $targetId=trim((string)(body()['user_id']??''));
  if($targetId==='' || $targetId===$u['id']) out(['error'=>'یک عضو دیگر را برای انتقال مالکیت انتخاب کنید'],422);
  $pdo=db(); $pdo->beginTransaction();
  $q=$pdo->prepare("SELECT role FROM room_members WHERE room_id=:r AND user_id=:u FOR UPDATE");
  $q->execute(['r'=>$groupId,'u'=>$u['id']]); $actor=$q->fetch();
  if(!$actor || $actor['role']!=='owner') { $pdo->rollBack(); out(['error'=>'فقط مالک فعلی می‌تواند مالکیت را منتقل کند'],403); }
  $q=$pdo->prepare("SELECT role FROM room_members WHERE room_id=:r AND user_id=:u FOR UPDATE");
  $q->execute(['r'=>$groupId,'u'=>$targetId]); $target=$q->fetch();
  if(!$target) { $pdo->rollBack(); out(['error'=>'مالک جدید باید از اعضای فعلی گروه باشد'],404); }
  $pdo->prepare("UPDATE room_members SET role='admin' WHERE room_id=:r AND user_id=:u")->execute(['r'=>$groupId,'u'=>$u['id']]);
  $pdo->prepare("UPDATE room_members SET role='owner' WHERE room_id=:r AND user_id=:u")->execute(['r'=>$groupId,'u'=>$targetId]);
  $pdo->commit(); out(['transferred'=>true,'new_owner_id'=>$targetId]);
 }
 if($method==='POST' && preg_match('#^/v1/groups/([0-9a-f-]+)/invitations$#i',$path,$m)) {
  $groupId=$m[1]; $target=trim((string)(body()['user_id']??''));
  if($target==='' || $target===$u['id']) out(['error'=>'یک کاربر دیگر را برای دعوت انتخاب کنید'],422);
  $pdo=db();
  $q=$pdo->prepare("SELECT role FROM room_members WHERE room_id=:r AND user_id=:u");
  $q->execute(['r'=>$groupId,'u'=>$u['id']]); $actor=$q->fetch();
  if(!$actor || !in_array($actor['role'],['owner','admin'],true)) out(['error'=>'فقط مالک یا مدیر گروه می‌تواند دعوت ارسال کند'],403);
  $q=$pdo->prepare('SELECT id FROM users WHERE id=:id AND is_blocked=FALSE'); $q->execute(['id'=>$target]);
  if(!$q->fetch()) out(['error'=>'کاربر مقصد پیدا نشد'],404);
  $q=$pdo->prepare('SELECT 1 FROM rooms WHERE id=:r AND is_public=FALSE'); $q->execute(['r'=>$groupId]);
  if(!$q->fetch()) out(['error'=>'گروه خصوصی پیدا نشد'],404);
  $q=$pdo->prepare('SELECT 1 FROM room_members WHERE room_id=:r AND user_id=:u'); $q->execute(['r'=>$groupId,'u'=>$target]);
  if($q->fetch()) out(['error'=>'این کاربر از قبل عضو گروه است'],409);
  $q=$pdo->prepare('SELECT 1 FROM user_blocks WHERE (blocker_id=:a AND blocked_id=:b) OR (blocker_id=:b2 AND blocked_id=:a2)');
  $q->execute(['a'=>$u['id'],'b'=>$target,'b2'=>$target,'a2'=>$u['id']]);
  if($q->fetch()) out(['error'=>'به‌دلیل تنظیمات مسدودسازی امکان دعوت وجود ندارد'],403);
  $q=$pdo->prepare("INSERT INTO group_invitations(room_id,inviter_id,invitee_id) VALUES(:r,:i,:u) ON CONFLICT(room_id,invitee_id) WHERE status='pending' DO NOTHING RETURNING id,status,created_at");
  $q->execute(['r'=>$groupId,'i'=>$u['id'],'u'=>$target]); $invitation=$q->fetch();
  if(!$invitation) out(['error'=>'برای این کاربر دعوت در انتظار پاسخ وجود دارد'],409);
  out(['invitation'=>$invitation],201);
 }
 if($method==='GET' && $path==='/v1/group-invitations') {
  $q=db()->prepare("SELECT gi.id,gi.room_id,gi.inviter_id,gi.created_at,r.title AS group_title,COALESCE(NULLIF(u.display_name,''),'کاربر گپینو') AS inviter_name FROM group_invitations gi JOIN rooms r ON r.id=gi.room_id JOIN users u ON u.id=gi.inviter_id WHERE gi.invitee_id=:u AND gi.status='pending' AND r.is_public=FALSE ORDER BY gi.created_at DESC LIMIT 100");
  $q->execute(['u'=>$u['id']]); out(['invitations'=>$q->fetchAll()]);
 }
 if($method==='POST' && preg_match('#^/v1/group-invitations/([0-9a-f-]+)/respond$#i',$path,$m)) {
  $accept=filter_var(body()['accept']??false,FILTER_VALIDATE_BOOLEAN);
  $pdo=db(); $pdo->beginTransaction();
  $q=$pdo->prepare("SELECT gi.*,r.is_public FROM group_invitations gi JOIN rooms r ON r.id=gi.room_id WHERE gi.id=:id AND gi.invitee_id=:u FOR UPDATE");
  $q->execute(['id'=>$m[1],'u'=>$u['id']]); $inv=$q->fetch();
  if(!$inv || $inv['status']!=='pending' || pgBool($inv['is_public'])) { $pdo->rollBack(); out(['error'=>'دعوت معتبر یا فعالی پیدا نشد'],404); }
  if($accept) {
   // An invitation is no longer valid if its sender lost group privileges.
   $inviterRole=$pdo->prepare("SELECT role FROM room_members WHERE room_id=:r AND user_id=:u FOR UPDATE");
   $inviterRole->execute(['r'=>$inv['room_id'],'u'=>$inv['inviter_id']]);
   $role=$inviterRole->fetchColumn();
   if(!in_array($role,['owner','admin'],true)) {
    $pdo->prepare("UPDATE group_invitations SET status='cancelled',responded_at=NOW() WHERE id=:id AND status='pending'")
        ->execute(['id'=>$inv['id']]);
    $pdo->commit();
    out(['error'=>'دعوت به‌دلیل تغییر دسترسی دعوت‌کننده دیگر معتبر نیست'],409);
   }
   $blocked=$pdo->prepare('SELECT 1 FROM user_blocks WHERE (blocker_id=:a AND blocked_id=:b) OR (blocker_id=:b2 AND blocked_id=:a2)');
   $blocked->execute(['a'=>$u['id'],'b'=>$inv['inviter_id'],'b2'=>$inv['inviter_id'],'a2'=>$u['id']]);
   if($blocked->fetch()) { $pdo->rollBack(); out(['error'=>'به‌دلیل تنظیمات مسدودسازی امکان پیوستن وجود ندارد'],403); }
   $pdo->prepare("INSERT INTO room_members(room_id,user_id,role) VALUES(:r,:u,'member') ON CONFLICT(room_id,user_id) DO NOTHING")->execute(['r'=>$inv['room_id'],'u'=>$u['id']]);
  }
  $status=$accept?'accepted':'declined';
  $pdo->prepare('UPDATE group_invitations SET status=:s,responded_at=NOW() WHERE id=:id')->execute(['s'=>$status,'id'=>$inv['id']]);
  $pdo->commit(); out(['responded'=>true,'status'=>$status,'room_id'=>$inv['room_id']]);
 }
 if($method==='GET' && preg_match('#^/v1/groups/([0-9a-f-]+)/members$#i',$path,$m)) {
  $groupId=$m[1];
  $q=db()->prepare("SELECT rm.role FROM room_members rm JOIN rooms r ON r.id=rm.room_id WHERE rm.room_id=:r AND rm.user_id=:u AND r.is_public=FALSE");
  $q->execute(['r'=>$groupId,'u'=>$u['id']]);
  if(!$q->fetch()) out(['error'=>'فقط اعضای گروه به فهرست اعضا دسترسی دارند'],403);
  $q=db()->prepare("SELECT rm.user_id,rm.role,rm.joined_at,COALESCE(NULLIF(u.display_name,''),'کاربر گپینو') AS display_name,u.avatar_url FROM room_members rm JOIN users u ON u.id=rm.user_id WHERE rm.room_id=:r ORDER BY CASE rm.role WHEN 'owner' THEN 0 WHEN 'admin' THEN 1 ELSE 2 END,rm.joined_at ASC");
  $q->execute(['r'=>$groupId]); out(['members'=>$q->fetchAll()]);
 }
 if($method==='POST' && preg_match('#^/v1/groups/([0-9a-f-]+)/members$#i',$path,$m)) {
  out(['error'=>'افزودن مستقیم عضو غیرفعال است؛ برای پیوستن باید دعوت ارسال و توسط کاربر پذیرفته شود'],410);
 }

 if($method==='GET' && $path==='/v1/users/lookup') {
  $phone=trim((string)($_GET['phone']??''));
  if(!preg_match('/^\+?[0-9]{10,15}$/',$phone)) out(['error'=>'شماره موبایل معتبر نیست'],422);
  $q=db()->prepare('SELECT id,display_name FROM users WHERE phone=:p AND is_blocked=FALSE LIMIT 1');
  $q->execute(['p'=>$phone]); $found=$q->fetch();
  if(!$found) out(['error'=>'کاربری با این شماره پیدا نشد'],404);
  out(['user'=>$found]);
 }
 if($method==='GET' && $path==='/v1/conversations') {
  $q=db()->prepare("SELECT c.id AS conversation_id, other.id AS user_id,
    COALESCE(NULLIF(other.display_name,''), other.phone) AS display_name,
    other.avatar_url, latest.body AS last_message, latest.created_at AS last_message_at
    FROM conversations c
    JOIN conversation_members mine ON mine.conversation_id=c.id AND mine.user_id=:user_id
    JOIN conversation_members peer ON peer.conversation_id=c.id AND peer.user_id<>mine.user_id
    JOIN users other ON other.id=peer.user_id AND other.is_blocked=FALSE
    LEFT JOIN LATERAL (
      SELECT body, created_at FROM messages
      WHERE conversation_id=c.id ORDER BY created_at DESC LIMIT 1
    ) latest ON TRUE
    ORDER BY COALESCE(latest.created_at,c.created_at) DESC LIMIT 100");
  $q->execute(['user_id'=>$u['id']]);
  out(['conversations'=>$q->fetchAll()]);
 }
 if($method==='POST' && preg_match('#^/v1/users/([0-9a-f-]+)/block$#i',$path,$m)) {
  $target=$m[1];
  if($target===$u['id']) out(['error'=>'نمی‌توانید حساب خودتان را مسدود کنید'],422);
  $q=db()->prepare('SELECT id FROM users WHERE id=:id AND is_blocked=FALSE'); $q->execute(['id'=>$target]);
  if(!$q->fetch()) out(['error'=>'کاربر موردنظر پیدا نشد'],404);
  db()->prepare('INSERT INTO user_blocks(blocker_id,blocked_id) VALUES(:me,:target) ON CONFLICT DO NOTHING')->execute(['me'=>$u['id'],'target'=>$target]);
  out(['blocked'=>true]);
 }
 if($method==='POST' && preg_match('#^/v1/users/([0-9a-f-]+)/unblock$#i',$path,$m)) {
  db()->prepare('DELETE FROM user_blocks WHERE blocker_id=:me AND blocked_id=:target')->execute(['me'=>$u['id'],'target'=>$m[1]]);
  out(['unblocked'=>true]);
 }
 if($method==='POST' && $path==='/v1/reports') {
  $b=body(); $target=trim((string)($b['target_user_id']??'')); $message=trim((string)($b['message_id']??'')); $reason=trim((string)($b['reason']??''));
  if($reason==='' || mb_strlen($reason)>500 || ($target==='' && $message==='')) out(['error'=>'علت گزارش و کاربر یا پیام موردنظر الزامی است'],422);
  if($target!=='' && $target===$u['id']) out(['error'=>'گزارش خودتان امکان‌پذیر نیست'],422);
  if($message!=='') {
   $q=db()->prepare('SELECT sender_id,conversation_id,room_id FROM messages WHERE id=:id AND (conversation_id IN (SELECT conversation_id FROM conversation_members WHERE user_id=:u) OR room_id IN (SELECT room_id FROM room_members WHERE user_id=:u2) OR room_id IN (SELECT id FROM rooms WHERE is_public=TRUE))');
   $q->execute(['id'=>$message,'u'=>$u['id'],'u2'=>$u['id']]); $msg=$q->fetch();
   if(!$msg) out(['error'=>'پیام برای گزارش پیدا نشد'],404);
   if($target==='' && $msg['sender_id']===$u['id']) out(['error'=>'گزارش پیام خودتان امکان‌پذیر نیست'],422);
   if($target==='' ) $target=$msg['sender_id']; elseif($target!==$msg['sender_id']) out(['error'=>'کاربر گزارش‌شده با فرستنده پیام مطابقت ندارد'],422);
  }
  $q=db()->prepare('SELECT id FROM users WHERE id=:id AND is_blocked=FALSE'); $q->execute(['id'=>$target]);
  if(!$q->fetch()) out(['error'=>'کاربر گزارش‌شده پیدا نشد'],404);
  $pdo=db(); $pdo->beginTransaction();
  try {
   // Serialize reports per account so parallel requests cannot bypass the rolling limit.
   $pdo->prepare("SELECT pg_advisory_xact_lock(hashtext('report:' || :reporter))")->execute(['reporter'=>$u['id']]);
   $q=$pdo->prepare("SELECT COUNT(*) FROM reports WHERE reporter_id=:r AND created_at>=NOW()-INTERVAL '10 minutes'");
   $q->execute(['r'=>$u['id']]);
   if((int)$q->fetchColumn()>=5) {
    $pdo->rollBack();
    out(['error'=>'محدودیت ثبت گزارش: حداکثر ۵ گزارش در هر ۱۰ دقیقه'],429);
   }
   $q=$pdo->prepare('INSERT INTO reports(reporter_id,target_user_id,message_id,reason) VALUES(:r,:t,:m,:reason) RETURNING id,status,created_at');
   $q->execute(['r'=>$u['id'],'t'=>$target,'m'=>$message!==''?$message:null,'reason'=>$reason]);
   $report=$q->fetch();
   $pdo->commit();
   out(['report'=>$report],201);
  } catch(Throwable $e) {
   if($pdo->inTransaction()) $pdo->rollBack();
   throw $e;
  }
 }
 if($method==='GET' && $path==='/v1/chat-requests') {
  $q=db()->prepare("SELECT r.id,r.sender_id,r.recipient_id,r.status,r.coins_charged,r.created_at,r.responded_at,
    CASE WHEN r.sender_id=:me THEN 'sent' ELSE 'received' END AS direction,
    COALESCE(NULLIF(peer.display_name,''),peer.phone) AS peer_name,peer.avatar_url
    FROM chat_requests r
    JOIN users peer ON peer.id=CASE WHEN r.sender_id=:me2 THEN r.recipient_id ELSE r.sender_id END
    WHERE r.sender_id=:me3 OR r.recipient_id=:me4
    ORDER BY r.created_at DESC LIMIT 100");
  $q->execute(['me'=>$u['id'],'me2'=>$u['id'],'me3'=>$u['id'],'me4'=>$u['id']]);
  $requests=$q->fetchAll();
  $q=db()->prepare("SELECT COUNT(*) FROM chat_requests WHERE sender_id=:u AND created_at>=date_trunc('day',NOW())");
  $q->execute(['u'=>$u['id']]); $used=(int)$q->fetchColumn();
  $q=db()->query("SELECT setting_value #>> '{}' FROM revenue_settings WHERE setting_key='chat_request_coin_cost'");
  $cost=(int)$q->fetchColumn();
  out(['requests'=>$requests,'free_requests_remaining'=>max(0,6-$used),'coin_cost'=>$cost]);
 }
 if($method==='POST' && $path==='/v1/chat-requests') {
  $b=body(); $other=trim((string)($b['user_id']??''));
  if($other===''||$other===$u['id']) out(['error'=>'کاربر مقصد معتبر نیست'],422);
  $pdo=db(); $pdo->beginTransaction();
  try {
   $pdo->prepare('SELECT pg_advisory_xact_lock(hashtext(:u))')->execute(['u'=>$u['id']]);
   $q=$pdo->prepare('SELECT id FROM users WHERE id=:id AND is_blocked=FALSE'); $q->execute(['id'=>$other]);
   if(!$q->fetch()) { $pdo->rollBack(); out(['error'=>'کاربر مقصد پیدا نشد'],404); }
   $q=$pdo->prepare('SELECT 1 FROM user_blocks WHERE (blocker_id=:me AND blocked_id=:other) OR (blocker_id=:other2 AND blocked_id=:me2)');
   $q->execute(['me'=>$u['id'],'other'=>$other,'other2'=>$other,'me2'=>$u['id']]);
   if($q->fetch()) { $pdo->rollBack(); out(['error'=>'امکان شروع گفتگو به‌دلیل تنظیمات مسدودسازی وجود ندارد'],403); }
   $q=$pdo->prepare('SELECT c.id FROM conversations c JOIN conversation_members a ON a.conversation_id=c.id AND a.user_id=:a JOIN conversation_members b ON b.conversation_id=c.id AND b.user_id=:b LIMIT 1');
   $q->execute(['a'=>$u['id'],'b'=>$other]); $existing=$q->fetchColumn();
   if($existing) { $pdo->commit(); out(['conversation_id'=>$existing,'already_connected'=>true,'coins_charged'=>0]); }
   $q=$pdo->prepare("SELECT id,status,conversation_id FROM chat_requests WHERE sender_id=:s AND recipient_id=:r ORDER BY created_at DESC LIMIT 1");
   $q->execute(['s'=>$u['id'],'r'=>$other]); $previous=$q->fetch();
   if($previous) {
    $pdo->commit();
    out(['request_id'=>$previous['id'],'status'=>$previous['status'],'conversation_id'=>$previous['conversation_id'],
      'duplicate'=>true,'coins_charged'=>0,'message'=>'برای این مخاطب قبلاً درخواست ثبت شده است؛ سهمیه یا سکه دیگری مصرف نشد.']);
   }
   $q=$pdo->prepare("SELECT COUNT(*) FROM chat_requests WHERE sender_id=:u AND created_at>=date_trunc('day',NOW())");
   $q->execute(['u'=>$u['id']]); $used=(int)$q->fetchColumn();
   $charged=0;
   if($used>=6) {
    $q=$pdo->query("SELECT setting_value #>> '{}' FROM revenue_settings WHERE setting_key='chat_request_coin_cost'");
    $cost=(int)$q->fetchColumn();
    if($cost<=0) { $pdo->rollBack(); out(['error'=>'سهمیه رایگان امروز تمام شده و هزینه درخواست اضافه هنوز توسط مدیر تنظیم نشده است.'],402); }
    $pdo->prepare('INSERT INTO coin_wallets(user_id) VALUES(:u) ON CONFLICT(user_id) DO NOTHING')->execute(['u'=>$u['id']]);
    $q=$pdo->prepare('SELECT purchased_balance,bonus_balance FROM coin_wallets WHERE user_id=:u FOR UPDATE');
    $q->execute(['u'=>$u['id']]); $wallet=$q->fetch();
    $total=(int)$wallet['purchased_balance']+(int)$wallet['bonus_balance'];
    if($total<$cost) { $pdo->rollBack(); out(['error'=>'موجودی سکه برای این درخواست کافی نیست.'],402); }
    $bonusSpent=min((int)$wallet['bonus_balance'],$cost); $purchasedSpent=$cost-$bonusSpent;
    $q=$pdo->prepare('UPDATE coin_wallets SET purchased_balance=purchased_balance-:p,bonus_balance=bonus_balance-:b,updated_at=NOW() WHERE user_id=:u');
    $q->execute(['p'=>$purchasedSpent,'b'=>$bonusSpent,'u'=>$u['id']]); $charged=$cost;
   }
   $q=$pdo->prepare("INSERT INTO chat_requests(sender_id,recipient_id,coins_charged) VALUES(:s,:r,:c) RETURNING id,status,coins_charged");
   $q->execute(['s'=>$u['id'],'r'=>$other,'c'=>$charged]); $request=$q->fetch();
   if($charged>0) {
    $q=$pdo->prepare("INSERT INTO coin_transactions(user_id,transaction_type,purchased_delta,bonus_delta,reference_key,description) VALUES(:u,'spend',:p,:b,:ref,'هزینه درخواست گفتگوی خصوصی')");
    $q->execute(['u'=>$u['id'],'p'=>-$purchasedSpent,'b'=>-$bonusSpent,'ref'=>'chatreq:'.$request['id']]);
   }
   $pdo->commit(); out(['request'=>$request,'free_requests_remaining'=>max(0,5-$used),'coins_charged'=>$charged],201);
  } catch(Throwable $e) { if($pdo->inTransaction()) $pdo->rollBack(); throw $e; }
 }
 if($method==='POST' && preg_match('#^/v1/chat-requests/([0-9a-f-]+)/cancel$#i',$path,$m)) {
  $pdo=db(); $pdo->beginTransaction();
  try {
   $q=$pdo->prepare('SELECT id,sender_id,status,coins_charged FROM chat_requests WHERE id=:id FOR UPDATE');
   $q->execute(['id'=>$m[1]]); $request=$q->fetch();
   if(!$request || $request['sender_id']!==$u['id']) { $pdo->rollBack(); out(['error'=>'فقط فرستنده درخواست می‌تواند آن را لغو کند'],403); }
   if($request['status']!=='pending') { $pdo->rollBack(); out(['error'=>'فقط درخواست در انتظار پاسخ قابل لغو است'],409); }
   $pdo->prepare("UPDATE chat_requests SET status='cancelled',responded_at=NOW() WHERE id=:id")->execute(['id'=>$m[1]]);
   $pdo->commit();
   out(['status'=>'cancelled','coins_charged'=>(int)$request['coins_charged'],'refund_issued'=>false,
     'message'=>'درخواست لغو شد. لغو درخواست به‌معنای بازگشت خودکار سکه نیست.']);
  } catch(Throwable $e) { if($pdo->inTransaction()) $pdo->rollBack(); throw $e; }
 }
 if($method==='POST' && preg_match('#^/v1/chat-requests/([0-9a-f-]+)/respond$#i',$path,$m)) {
  $b=body(); $decision=(string)($b['decision']??'');
  if(!in_array($decision,['accepted','declined'],true)) out(['error'=>'تصمیم نامعتبر است'],422);
  $pdo=db(); $pdo->beginTransaction();
  try {
   $q=$pdo->prepare('SELECT * FROM chat_requests WHERE id=:id FOR UPDATE'); $q->execute(['id'=>$m[1]]); $request=$q->fetch();
   if(!$request || $request['recipient_id']!==$u['id']) { $pdo->rollBack(); out(['error'=>'درخواست پیدا نشد'],404); }
   if($request['status']!=='pending') { $pdo->rollBack(); out(['error'=>'این درخواست قبلاً تعیین تکلیف شده است'],409); }
   if($decision==='declined') {
    $pdo->prepare("UPDATE chat_requests SET status='declined',responded_at=NOW() WHERE id=:id")->execute(['id'=>$m[1]]);
    $pdo->commit(); out(['status'=>'declined','message'=>'درخواست رد شد.']);
   }
   $q=$pdo->prepare('SELECT id FROM users WHERE id=:id AND is_blocked=FALSE'); $q->execute(['id'=>$request['sender_id']]);
   if(!$q->fetch()) { $pdo->rollBack(); out(['error'=>'حساب درخواست‌دهنده در دسترس نیست'],404); }
   $q=$pdo->prepare('SELECT 1 FROM user_blocks WHERE (blocker_id=:me AND blocked_id=:other) OR (blocker_id=:other2 AND blocked_id=:me2)');
   $q->execute(['me'=>$u['id'],'other'=>$request['sender_id'],'other2'=>$request['sender_id'],'me2'=>$u['id']]);
   if($q->fetch()) { $pdo->rollBack(); out(['error'=>'به‌دلیل تنظیمات مسدودسازی امکان پذیرش وجود ندارد'],403); }
   // Serialize acceptance for this user pair, preventing duplicate conversations
   // when reciprocal pending requests are accepted concurrently.
   $pdo->prepare("SELECT pg_advisory_xact_lock(hashtext(LEAST(:a,:b)||':'||GREATEST(:a2,:b2)))")
       ->execute(['a'=>$u['id'],'b'=>$request['sender_id'],'a2'=>$u['id'],'b2'=>$request['sender_id']]);
   $q=$pdo->prepare('SELECT c.id FROM conversations c JOIN conversation_members a ON a.conversation_id=c.id AND a.user_id=:a JOIN conversation_members b ON b.conversation_id=c.id AND b.user_id=:b LIMIT 1');
   $q->execute(['a'=>$u['id'],'b'=>$request['sender_id']]); $conversation=$q->fetchColumn();
   if(!$conversation) {
    $conversation=$pdo->query('INSERT INTO conversations DEFAULT VALUES RETURNING id')->fetchColumn();
    $q=$pdo->prepare('INSERT INTO conversation_members(conversation_id,user_id) VALUES(:c,:u)');
    $q->execute(['c'=>$conversation,'u'=>$request['sender_id']]); $q->execute(['c'=>$conversation,'u'=>$u['id']]);
   }
   $pdo->prepare("UPDATE chat_requests SET status='accepted',conversation_id=:c,responded_at=NOW() WHERE id=:id")->execute(['c'=>$conversation,'id'=>$m[1]]);
   $pdo->commit(); out(['status'=>'accepted','conversation_id'=>$conversation]);
  } catch(Throwable $e) { if($pdo->inTransaction()) $pdo->rollBack(); throw $e; }
 }
 if($method==='POST' && $path==='/v1/conversations') out(['error'=>'شروع گفتگوی خصوصی باید از مسیر درخواست و پذیرش انجام شود.'],410);

 if($method==='POST' && preg_match('#^/v1/messages/([0-9a-f-]+)/edit$#i',$path,$m)) {
  $b=body(); $text=trim((string)($b['body']??''));
  if($text==='' || mb_strlen($text)>5000) out(['error'=>'متن پیام باید بین ۱ تا ۵۰۰۰ نویسه باشد'],422);
  $q=db()->prepare("UPDATE messages m SET body=:body,edited_at=NOW() WHERE m.id=:id AND m.sender_id=:sender AND m.deleted_at IS NULL AND ((m.conversation_id IS NOT NULL AND EXISTS(SELECT 1 FROM conversation_members cm WHERE cm.conversation_id=m.conversation_id AND cm.user_id=:editor)) OR (m.room_id IS NOT NULL AND EXISTS(SELECT 1 FROM rooms r WHERE r.id=m.room_id AND (r.is_public=TRUE OR EXISTS(SELECT 1 FROM room_members rm WHERE rm.room_id=m.room_id AND rm.user_id=:editor2))))) RETURNING m.*");
  $q->execute(['body'=>$text,'id'=>$m[1],'sender'=>$u['id'],'editor'=>$u['id'],'editor2'=>$u['id']]); $updated=$q->fetch();
  if(!$updated) out(['error'=>'فقط می‌توانید پیام حذف‌نشده خودتان را ویرایش کنید'],404);
  out(['message'=>$updated]);
 }
 if($method==='POST' && preg_match('#^/v1/messages/([0-9a-f-]+)/delete$#i',$path,$m)) {
  $q=db()->prepare("UPDATE messages m SET body='این پیام حذف شده است',attachment_url=NULL,deleted_at=NOW(),edited_at=NULL WHERE m.id=:id AND m.sender_id=:sender AND m.deleted_at IS NULL AND ((m.conversation_id IS NOT NULL AND EXISTS(SELECT 1 FROM conversation_members cm WHERE cm.conversation_id=m.conversation_id AND cm.user_id=:editor)) OR (m.room_id IS NOT NULL AND EXISTS(SELECT 1 FROM rooms r WHERE r.id=m.room_id AND (r.is_public=TRUE OR EXISTS(SELECT 1 FROM room_members rm WHERE rm.room_id=m.room_id AND rm.user_id=:editor2))))) RETURNING m.id,m.deleted_at");
  $q->execute(['id'=>$m[1],'sender'=>$u['id'],'editor'=>$u['id'],'editor2'=>$u['id']]); $deleted=$q->fetch();
  if(!$deleted) out(['error'=>'فقط می‌توانید پیام حذف‌نشده خودتان را حذف کنید'],404);
  out(['message'=>$deleted]);
 }
 if($method==='POST' && $path==='/v1/messages') {
  $b=body(); $conv=$b['conversation_id']??null; $room=$b['room_id']??null;
  $msg=trim((string)($b['body']??'')); $attachment=trim((string)($b['attachment_url']??''));
  if(($conv?1:0)+($room?1:0)!==1 || ($msg==='' && $attachment==='') || mb_strlen($msg)>5000) out(['error'=>'Provide one destination and a message or attachment'],422);
  if($attachment!=='') {
   $parts=parse_url($attachment);
   if(strlen($attachment)>2048 || filter_var($attachment,FILTER_VALIDATE_URL)===false ||
      !is_array($parts) || strtolower((string)($parts['scheme']??''))!=='https' ||
      empty($parts['host']) || isset($parts['user']) || isset($parts['pass']) ||
      preg_match('/[\\x00-\\x20\\x7f]/',$attachment)) {
    out(['error'=>'نشانی فایل پیوست معتبر نیست؛ فقط نشانی HTTPS مجاز است'],422);
   }
  }
  if($conv){$q=db()->prepare('SELECT 1 FROM conversation_members WHERE conversation_id=:c AND user_id=:u');$q->execute(['c'=>$conv,'u'=>$u['id']]);if(!$q->fetch())out(['error'=>'Not a conversation member'],403);$blocked=db()->prepare('SELECT 1 FROM conversation_members peer JOIN user_blocks b ON (b.blocker_id=peer.user_id AND b.blocked_id=:me) OR (b.blocker_id=:me2 AND b.blocked_id=peer.user_id) WHERE peer.conversation_id=:c AND peer.user_id<>:me3');$blocked->execute(['me'=>$u['id'],'me2'=>$u['id'],'c'=>$conv,'me3'=>$u['id']]);if($blocked->fetch())out(['error'=>'ارسال پیام به‌دلیل مسدودسازی امکان‌پذیر نیست'],403);} else {$q=db()->prepare('SELECT 1 FROM rooms r WHERE r.id=:r AND (r.is_public=TRUE OR EXISTS(SELECT 1 FROM room_members rm WHERE rm.room_id=r.id AND rm.user_id=:u))');$q->execute(['r'=>$room,'u'=>$u['id']]);if(!$q->fetch())out(['error'=>'Room not found or membership required'],403);}
  $replyTo=trim((string)($b['reply_to']??'')); if($replyTo!=='') { if($conv) { $q=db()->prepare('SELECT id FROM messages WHERE id=:id AND conversation_id=:destination'); $q->execute(['id'=>$replyTo,'destination'=>$conv]); } else { $q=db()->prepare('SELECT id FROM messages WHERE id=:id AND room_id=:destination'); $q->execute(['id'=>$replyTo,'destination'=>$room]); } if(!$q->fetch()) out(['error'=>'پیام موردنظر برای پاسخ پیدا نشد'],404); }
  $clientId=trim((string)($b['client_message_id']??'')); if($clientId!=='' && strlen($clientId)>100) out(['error'=>'Invalid client message id'],422); if($clientId!==''){$q=db()->prepare('INSERT INTO messages(sender_id,conversation_id,room_id,body,attachment_url,client_message_id,reply_to) VALUES(:u,:c,:r,:b,:a,:k,:reply) ON CONFLICT (sender_id,client_message_id) WHERE client_message_id IS NOT NULL DO UPDATE SET client_message_id=messages.client_message_id WHERE messages.conversation_id IS NOT DISTINCT FROM EXCLUDED.conversation_id AND messages.room_id IS NOT DISTINCT FROM EXCLUDED.room_id AND messages.body IS NOT DISTINCT FROM EXCLUDED.body AND messages.attachment_url IS NOT DISTINCT FROM EXCLUDED.attachment_url AND messages.reply_to IS NOT DISTINCT FROM EXCLUDED.reply_to RETURNING *');$q->execute(['u'=>$u['id'],'c'=>$conv,'r'=>$room,'b'=>$msg?:null,'a'=>$attachment!==''?$attachment:null,'k'=>$clientId,'reply'=>$replyTo!==''?$replyTo:null]);$saved=$q->fetch();if(!$saved)out(['error'=>'شناسه ارسال قبلاً برای پیام دیگری استفاده شده است'],409);}else{$q=db()->prepare('INSERT INTO messages(sender_id,conversation_id,room_id,body,attachment_url,reply_to) VALUES(:u,:c,:r,:b,:a,:reply) RETURNING *');$q->execute(['u'=>$u['id'],'c'=>$conv,'r'=>$room,'b'=>$msg?:null,'a'=>$attachment!==''?$attachment:null,'reply'=>$replyTo!==''?$replyTo:null]);$saved=$q->fetch();}out(['message'=>$saved],201);
 }
 if($method==='GET' && preg_match('#^/v1/(conversations|rooms)/([0-9a-f-]+)/messages$#i',$path,$m)) {
  $kind=$m[1]; $id=$m[2]; $pdo=db(); $pdo->beginTransaction();
  if($kind==='conversations') {
   $q=$pdo->prepare('SELECT 1 FROM conversation_members WHERE conversation_id=:c AND user_id=:u');
   $q->execute(['c'=>$id,'u'=>$u['id']]);
   if(!$q->fetch()) { $pdo->rollBack(); out(['error'=>'Forbidden'],403); }
   $mark=$pdo->prepare('INSERT INTO message_reads(message_id,user_id) SELECT id,:reader FROM messages WHERE conversation_id=:conversation_id AND sender_id<>:sender ON CONFLICT(message_id,user_id) DO NOTHING');
   $mark->execute(['reader'=>$u['id'],'conversation_id'=>$id,'sender'=>$u['id']]);
   $q=$pdo->prepare('SELECT m.*, EXISTS(SELECT 1 FROM message_reads mr JOIN conversation_members cm ON cm.user_id=mr.user_id AND cm.conversation_id=m.conversation_id WHERE mr.message_id=m.id AND mr.user_id<>:reader) AS is_read_by_peer, 0::int AS read_count FROM messages m WHERE m.conversation_id=:conversation_id ORDER BY m.created_at DESC LIMIT 100');
   $q->execute(['reader'=>$u['id'],'conversation_id'=>$id]);
  } else {
   $q=$pdo->prepare('SELECT 1 FROM rooms r WHERE r.id=:r AND (r.is_public=TRUE OR EXISTS(SELECT 1 FROM room_members rm WHERE rm.room_id=r.id AND rm.user_id=:u))');
   $q->execute(['r'=>$id,'u'=>$u['id']]);
   if(!$q->fetch()) { $pdo->rollBack(); out(['error'=>'Forbidden'],403); }
   $mark=$pdo->prepare('INSERT INTO message_reads(message_id,user_id) SELECT id,:reader FROM messages WHERE room_id=:room_id AND sender_id<>:sender ON CONFLICT(message_id,user_id) DO NOTHING');
   $mark->execute(['reader'=>$u['id'],'room_id'=>$id,'sender'=>$u['id']]);
   $q=$pdo->prepare('SELECT m.*, COUNT(mr.user_id)::int AS read_count, FALSE AS is_read_by_peer FROM messages m LEFT JOIN message_reads mr ON mr.message_id=m.id WHERE m.room_id=:room_id GROUP BY m.id ORDER BY m.created_at DESC LIMIT 100');
   $q->execute(['room_id'=>$id]);
  }
  $messages=$q->fetchAll(); $pdo->commit(); out(['messages'=>$messages]);
 }
 if($method==='GET' && $path==='/v1/subscription') { $q=db()->prepare("SELECT plan,status,starts_at,ends_at FROM subscriptions WHERE user_id=:u ORDER BY created_at DESC LIMIT 1");$q->execute(['u'=>$u['id']]);out(['subscription'=>$q->fetch()?:['plan'=>'free','status'=>'active']]); }
 if($method==='POST' && $path==='/v1/subscription/checkout') out(['error'=>'Payment provider integration and merchant credentials are required before checkout can be enabled'],501);
 require __DIR__.'/revenue.php';
 out(['error'=>'Not found'],404);
} catch(Throwable $e) { error_log((string)$e); out(['error'=>'Internal server error'],500); }
