<?php
declare(strict_types=1);
require dirname(__DIR__) . '/vendor/autoload.php';
use Dotenv\Dotenv;
use Firebase\JWT\JWT;
use Firebase\JWT\Key;

$base = dirname(__DIR__);
if (file_exists($base.'/.env')) Dotenv::createImmutable($base)->safeLoad();
header('Content-Type: application/json; charset=utf-8');
$corsOrigin = trim((string)($_ENV['CORS_ORIGIN'] ?? ''));
if ($corsOrigin !== '') {
    header('Access-Control-Allow-Origin: '.$corsOrigin);
    header('Vary: Origin');
}
header('Access-Control-Allow-Headers: Authorization, Content-Type');
header('Access-Control-Allow-Methods: GET, POST, PATCH, OPTIONS');
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') { http_response_code(204); exit; }
function out(array $data, int $status=200): never { http_response_code($status); echo json_encode($data, JSON_UNESCAPED_UNICODE|JSON_UNESCAPED_SLASHES); exit; }
function body(): array { $v=json_decode(file_get_contents('php://input'),true); return is_array($v)?$v:[]; }
function db(): PDO {
 static $pdo=null; if ($pdo) return $pdo;
 $dsn=sprintf('pgsql:host=%s;port=%s;dbname=%s',$_ENV['DB_HOST']??'127.0.0.1',$_ENV['DB_PORT']??'5432',$_ENV['DB_NAME']??'gapino');
 $pdo=new PDO($dsn,$_ENV['DB_USER']??'gapino',$_ENV['DB_PASSWORD']??'', [PDO::ATTR_ERRMODE=>PDO::ERRMODE_EXCEPTION,PDO::ATTR_DEFAULT_FETCH_MODE=>PDO::FETCH_ASSOC]); return $pdo;
}
function tokenFor(array $u): string { $secret=$_ENV['JWT_SECRET']??''; if(strlen($secret)<32) out(['error'=>'Server JWT secret is not configured'],500); return JWT::encode(['sub'=>$u['id'],'iat'=>time(),'exp'=>time()+60*60*24*7],$secret,'HS256'); }
function auth(): array {
 $h=$_SERVER['HTTP_AUTHORIZATION']??''; if(!preg_match('/Bearer\s+(.+)/i',$h,$m)) out(['error'=>'Authentication required'],401);
 try { $c=(array)JWT::decode($m[1],new Key($_ENV['JWT_SECRET']??'invalid', 'HS256')); }
 catch(Throwable $e) { out(['error'=>'Invalid or expired token'],401); }
 $q=db()->prepare('SELECT id,phone,display_name,avatar_url,bio,is_admin,is_blocked FROM users WHERE id=:id'); $q->execute(['id'=>$c['sub']??'']); $u=$q->fetch();
 if(!$u || $u['is_blocked']) out(['error'=>'Account unavailable'],403); return $u;
}
$method=$_SERVER['REQUEST_METHOD']; $path=parse_url($_SERVER['REQUEST_URI'],PHP_URL_PATH);
try {
 if($method==='GET' && $path==='/health') out(['ok'=>true,'service'=>'gapino-api']);
 if($method==='POST' && $path==='/v1/auth/request-otp') {
  $b=body(); $phone=trim((string)($b['phone']??'')); if(!preg_match('/^\+?[0-9]{10,15}$/',$phone)) out(['error'=>'Invalid phone number'],422);
  $recent=db()->prepare("SELECT COUNT(*) FROM otp_codes WHERE phone=:p AND created_at>NOW()-INTERVAL '15 minutes'");
  $recent->execute(['p'=>$phone]);
  if((int)$recent->fetchColumn()>=3) out(['error'=>'Too many code requests for this phone. Try again later.'],429);
  $requestIp=$_SERVER['REMOTE_ADDR']??'';
  if($requestIp!=='') {
   $ipRecent=db()->prepare("SELECT COUNT(*) FROM otp_codes WHERE request_ip=CAST(:ip AS inet) AND created_at>NOW()-INTERVAL '15 minutes'");
   $ipRecent->execute(['ip'=>$requestIp]);
   if((int)$ipRecent->fetchColumn()>=10) out(['error'=>'Too many verification requests from this network. Try again later.'],429);
  }
  $code=(string)random_int(100000,999999); $ttl=max(60,(int)($_ENV['OTP_TTL_SECONDS']??300));
  db()->prepare('INSERT INTO otp_codes(phone,code_hash,expires_at,request_ip) VALUES(:p,:h,NOW()+(:ttl || \' seconds\')::interval,CAST(:ip AS inet))')->execute(['p'=>$phone,'h'=>password_hash($code,PASSWORD_DEFAULT),'ttl'=>$ttl,'ip'=>$requestIp!==''?$requestIp:null]);
  // SMS delivery must be connected to a real provider before production use.
  if(($_ENV['APP_ENV']??'production')==='local') out(['message'=>'Local development OTP created','debug_code'=>$code]);
  $smsUrl = trim((string)($_ENV['SMS_PROVIDER_URL'] ?? ''));
  if($smsUrl === '' || empty($_ENV['SMS_PROVIDER_TOKEN'])) out(['error'=>'SMS provider is not configured'],503);
  if(!filter_var($smsUrl, FILTER_VALIDATE_URL) || strtolower((string)parse_url($smsUrl, PHP_URL_SCHEME)) !== 'https') {
   out(['error'=>'SMS provider must use HTTPS'],503);
  }
  $ch=curl_init($smsUrl);
  curl_setopt_array($ch,[
   CURLOPT_POST=>true,
   CURLOPT_RETURNTRANSFER=>true,
   CURLOPT_CONNECTTIMEOUT=>5,
   CURLOPT_TIMEOUT=>12,
   CURLOPT_FOLLOWLOCATION=>false,
   CURLOPT_PROTOCOLS=>CURLPROTO_HTTPS,
   CURLOPT_HTTPHEADER=>['Authorization: Bearer '.$_ENV['SMS_PROVIDER_TOKEN'],'Content-Type: application/json'],
   CURLOPT_POSTFIELDS=>json_encode(['to'=>$phone,'code'=>$code,'sender'=>$_ENV['SMS_SENDER']??''])
  ]);
  $res=curl_exec($ch);
  $status=(int)curl_getinfo($ch,CURLINFO_HTTP_CODE);
  curl_close($ch);
  if($res===false || $status>=300) out(['error'=>'SMS delivery failed'],502); out(['message'=>'Verification code sent']);
 }
 if($method==='POST' && $path==='/v1/auth/verify-otp') {
  $b=body(); $phone=trim((string)($b['phone']??'')); $code=(string)($b['code']??'');
  if(!preg_match('/^\+?[0-9]{10,15}$/',$phone) || !preg_match('/^[0-9]{6}$/',$code)) out(['error'=>'Invalid or expired verification code'],422);
  $pdo=db();
  $pdo->beginTransaction();
  $failedByPhone=$pdo->prepare("SELECT COALESCE(SUM(attempts),0) FROM otp_codes WHERE phone=:p AND created_at>NOW()-INTERVAL '15 minutes'");
  $failedByPhone->execute(['p'=>$phone]);
  if((int)$failedByPhone->fetchColumn()>=10) { $pdo->commit(); out(['error'=>'Too many failed verification attempts. Try again later.'],429); }
  $requestIp=$_SERVER['REMOTE_ADDR']??'';
  if($requestIp!=='') {
   $failedByIp=$pdo->prepare("SELECT COALESCE(SUM(attempts),0) FROM otp_codes WHERE request_ip=CAST(:ip AS inet) AND created_at>NOW()-INTERVAL '15 minutes'");
   $failedByIp->execute(['ip'=>$requestIp]);
   if((int)$failedByIp->fetchColumn()>=30) { $pdo->commit(); out(['error'=>'Too many failed verification attempts from this network. Try again later.'],429); }
  }
  $q=$pdo->prepare('SELECT * FROM otp_codes WHERE phone=:p AND consumed_at IS NULL AND expires_at>NOW() ORDER BY id DESC LIMIT 1 FOR UPDATE');
  $q->execute(['p'=>$phone]); $otp=$q->fetch();
  if(!$otp || (int)$otp['attempts']>=5 || !password_verify($code,$otp['code_hash'])) {
   if($otp) $pdo->prepare('UPDATE otp_codes SET attempts=attempts+1, consumed_at=CASE WHEN attempts+1>=5 THEN NOW() ELSE consumed_at END WHERE id=:id')->execute(['id'=>$otp['id']]);
   $pdo->commit();
   out(['error'=>'Invalid or expired verification code'],422);
  }
  $pdo->prepare('UPDATE otp_codes SET consumed_at=NOW() WHERE id=:id AND consumed_at IS NULL')->execute(['id'=>$otp['id']]);
  if($pdo->query('SELECT 1')->fetchColumn() === false) { $pdo->rollBack(); out(['error'=>'Verification failed'],422); }
  $pdo->commit();
  $q=db()->prepare('INSERT INTO users(phone) VALUES(:p) ON CONFLICT(phone) DO UPDATE SET updated_at=NOW() RETURNING id,phone,display_name,is_admin,is_blocked'); $q->execute(['p'=>$phone]); $u=$q->fetch(); if($u['is_blocked']) out(['error'=>'Account blocked'],403);
  out(['token'=>tokenFor($u),'user'=>$u]);
 }
 $u=auth();
 if($method==='GET' && $path==='/v1/me') out(['user'=>$u]);
 if($method==='POST' && $path==='/v1/me/profile') {
  $b=body();
  $name=trim((string)($b['display_name']??''));
  $bio=trim((string)($b['bio']??''));
  if($name!=='' && mb_strlen($name)>80) out(['error'=>'Display name is too long (max 80 characters)'],422);
  if(mb_strlen($bio)>300) out(['error'=>'Bio is too long (max 300 characters)'],422);
  $q=db()->prepare('UPDATE users SET display_name=:name,bio=:bio,updated_at=NOW() WHERE id=:id AND is_blocked=FALSE RETURNING id,phone,display_name,avatar_url,bio,is_admin,is_blocked');
  $q->execute(['name'=>$name!==''?$name:null,'bio'=>$bio!==''?$bio:null,'id'=>$u['id']]);
  $updated=$q->fetch();
  if(!$updated) out(['error'=>'Profile could not be updated'],404);
  out(['user'=>$updated]);
 }
 if($method==='PATCH' && $path==='/v1/admin/reports/status') {
  if(!$u['is_admin']) out(['error'=>'Administrator access required'],403);
  $b=body();
  $reportId=trim((string)($b['report_id']??''));
  $status=trim((string)($b['status']??''));
  $uuidPattern='/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i';
  if(!preg_match($uuidPattern,$reportId)) out(['error'=>'Invalid report reference'],422);
  if(!in_array($status,['reviewing','resolved','dismissed'],true)) out(['error'=>'Invalid report status transition'],422);
  $q=db()->prepare("UPDATE reports SET status=:status WHERE id=:id AND status IN ('open','reviewing') RETURNING id,status,reason,created_at");
  $q->execute(['status'=>$status,'id'=>$reportId]);
  $updated=$q->fetch();
  if(!$updated) out(['error'=>'Report was not found or is already closed'],404);
  out(['report'=>$updated]);
 }
 if($method==='GET' && $path==='/v1/admin/reports') {
  if(!$u['is_admin']) out(['error'=>'Administrator access required'],403);
  $status=trim((string)($_GET['status']??'open'));
  if(!in_array($status,['open','reviewing','resolved','dismissed','all'],true)) out(['error'=>'Invalid report status filter'],422);
  $limit=max(1,min(100,(int)($_GET['limit']??50)));
  $sql='SELECT r.id,r.reason,r.status,r.created_at,r.reporter_id,
   reporter.display_name AS reporter_name,r.target_user_id,
   target.display_name AS target_name,r.message_id,m.body AS message_body
   FROM reports r
   JOIN users reporter ON reporter.id=r.reporter_id
   LEFT JOIN users target ON target.id=r.target_user_id
   LEFT JOIN messages m ON m.id=r.message_id';
  if($status!=='all') $sql.=' WHERE r.status=:status';
  $sql.=' ORDER BY r.created_at ASC,r.id ASC LIMIT :limit';
  $q=db()->prepare($sql);
  if($status!=='all') $q->bindValue(':status',$status,PDO::PARAM_STR);
  $q->bindValue(':limit',$limit,PDO::PARAM_INT);
  $q->execute();
  out(['reports'=>$q->fetchAll()]);
 }
 if($method==='POST' && $path==='/v1/reports') {
  $b=body();
  $reason=trim((string)($b['reason']??''));
  $targetUserId=trim((string)($b['target_user_id']??''));
  $messageId=trim((string)($b['message_id']??''));
  if(mb_strlen($reason)<5 || mb_strlen($reason)>500) out(['error'=>'Report reason must contain 5 to 500 characters'],422);
  if(($targetUserId!=='')===($messageId!=='')) out(['error'=>'Exactly one report target is required'],422);
  $uuidPattern='/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i';
  $pdo=db();
  $resolvedTargetUserId=null;
  if($targetUserId!=='') {
   if(!preg_match($uuidPattern,$targetUserId)) out(['error'=>'Invalid report target'],422);
   if($targetUserId===$u['id']) out(['error'=>'You cannot report your own account'],422);
   $target=$pdo->prepare('SELECT id FROM users WHERE id=:id AND is_blocked=FALSE');
   $target->execute(['id'=>$targetUserId]);
   if(!$target->fetch()) out(['error'=>'Report target was not found'],404);
   $resolvedTargetUserId=$targetUserId;
  } else {
   if(!preg_match($uuidPattern,$messageId)) out(['error'=>'Invalid message reference'],422);
   $messageQuery=$pdo->prepare('SELECT id,sender_id,conversation_id,room_id FROM messages WHERE id=:id');
   $messageQuery->execute(['id'=>$messageId]);
   $reportedMessage=$messageQuery->fetch();
   if(!$reportedMessage) out(['error'=>'Message was not found'],404);
   if($reportedMessage['sender_id']===$u['id']) out(['error'=>'You cannot report your own message'],422);
   if($reportedMessage['conversation_id']!==null) {
    $membership=$pdo->prepare('SELECT 1 FROM conversation_members WHERE conversation_id=:c AND user_id=:u');
    $membership->execute(['c'=>$reportedMessage['conversation_id'],'u'=>$u['id']]);
    if(!$membership->fetch()) out(['error'=>'You cannot report a message outside your conversation'],403);
   } else {
    $roomCheck=$pdo->prepare('SELECT 1 FROM rooms WHERE id=:r AND is_public=TRUE');
    $roomCheck->execute(['r'=>$reportedMessage['room_id']]);
    if(!$roomCheck->fetch()) out(['error'=>'Message is not available for reporting'],403);
   }
   $resolvedTargetUserId=$reportedMessage['sender_id'];
  }
  $pdo->beginTransaction();
  $lock=$pdo->prepare('SELECT pg_advisory_xact_lock(hashtext(:key))');
  $lock->execute(['key'=>'report-rate:'.$u['id']]);
  $rate=$pdo->prepare("SELECT COUNT(*) FROM reports WHERE reporter_id=:u AND created_at>NOW()-INTERVAL '24 hours'");
  $rate->execute(['u'=>$u['id']]);
  if((int)$rate->fetchColumn()>=10) { $pdo->rollBack(); out(['error'=>'Daily report limit reached; try again later'],429); }
  $insert=$pdo->prepare('INSERT INTO reports(reporter_id,target_user_id,message_id,reason) VALUES(:reporter,:target,:message,:reason) RETURNING id,status,created_at');
  $insert->execute(['reporter'=>$u['id'],'target'=>$resolvedTargetUserId,'message'=>$messageId!==''?$messageId:null,'reason'=>$reason]);
  $report=$insert->fetch();
  $pdo->commit();
  out(['report'=>$report],201);
 }
 if($method==='POST' && $path==='/v1/rooms') {
  $b=body();
  $title=trim((string)($b['title']??''));
  $description=trim((string)($b['description']??''));
  if($title==='' || mb_strlen($title)>100 || mb_strlen($description)>500) out(['error'=>'Room title or description is invalid'],422);
  $pdo=db();
  $pdo->beginTransaction();
  $lock=$pdo->prepare('SELECT pg_advisory_xact_lock(hashtext(:key))');
  $lock->execute(['key'=>'room-create:'.$u['id']]);
  $rate=$pdo->prepare("SELECT COUNT(*) FROM rooms WHERE created_by=:u AND created_at>NOW()-INTERVAL '24 hours'");
  $rate->execute(['u'=>$u['id']]);
  if((int)$rate->fetchColumn()>=5) {
   $pdo->rollBack();
   out(['error'=>'You have reached the daily public room creation limit'],429);
  }
  $q=$pdo->prepare('INSERT INTO rooms(title,description,created_by) VALUES(:t,:d,:u) RETURNING *');
  $q->execute(['t'=>$title,'d'=>$description!==''?$description:null,'u'=>$u['id']]);
  $room=$q->fetch();
  $pdo->commit();
  out(['room'=>$room],201);
 }
 if($method==='GET' && $path==='/v1/rooms') { $q=db()->query('SELECT id,title,description,created_at FROM rooms WHERE is_public=TRUE ORDER BY created_at DESC LIMIT 100'); out(['rooms'=>$q->fetchAll()]); }
 if($method==='GET' && $path==='/v1/conversations') {
  $q=db()->prepare("SELECT c.id,peer.id AS peer_id,COALESCE(peer.display_name,peer.phone) AS peer_name,peer.avatar_url AS peer_avatar_url,latest.body AS last_message,latest.created_at AS last_message_at,c.created_at FROM conversations c JOIN conversation_members mine ON mine.conversation_id=c.id AND mine.user_id=:mine JOIN conversation_members peer_member ON peer_member.conversation_id=c.id AND peer_member.user_id<>:peer JOIN users peer ON peer.id=peer_member.user_id AND peer.is_blocked=FALSE LEFT JOIN LATERAL (SELECT body,created_at FROM messages WHERE conversation_id=c.id ORDER BY created_at DESC,id DESC LIMIT 1) latest ON TRUE ORDER BY COALESCE(latest.created_at,c.created_at) DESC LIMIT 100");
  $q->execute(['mine'=>$u['id'],'peer'=>$u['id']]);
  out(['conversations'=>$q->fetchAll()]);
 }
 if($method==='GET' && $path==='/v1/users/lookup') {
  $phone=trim((string)($_GET['phone']??''));
  if(!preg_match('/^\+?[0-9]{10,15}$/',$phone)) out(['error'=>'شماره موبایل معتبر نیست'],422);
  $pdo=db();
  $ip=$_SERVER['REMOTE_ADDR']??null;
  $pdo->beginTransaction();
  // Serialize checks by both account and source IP so concurrent requests cannot bypass limits.
  $lockKeys=['lookup-user:'.$u['id'],'lookup-ip:'.($ip??'unknown')];
  sort($lockKeys,SORT_STRING);
  $lock=$pdo->prepare('SELECT pg_advisory_xact_lock(hashtextextended(:lock_key,0))');
  foreach($lockKeys as $lockKey) $lock->execute(['lock_key'=>$lockKey]);
  $rate=$pdo->prepare("SELECT COUNT(*) FROM user_lookup_attempts WHERE requester_id=:u AND created_at>NOW()-INTERVAL '15 minutes'");
  $rate->execute(['u'=>$u['id']]); $userCount=(int)$rate->fetchColumn();
  $ipRate=$pdo->prepare("SELECT COUNT(*) FROM user_lookup_attempts WHERE request_ip=:ip AND created_at>NOW()-INTERVAL '15 minutes'");
  $ipRate->execute(['ip'=>$ip]); $ipCount=(int)$ipRate->fetchColumn();
  if($userCount>=20 || $ipCount>=60) { $pdo->rollBack(); out(['error'=>'تعداد جست‌وجو بیش از حد مجاز است؛ کمی بعد دوباره تلاش کنید.'],429); }
  $record=$pdo->prepare('INSERT INTO user_lookup_attempts(requester_id,request_ip) VALUES(:u,:ip)');
  $record->execute(['u'=>$u['id'],'ip'=>$ip]);
  $pdo->commit();
  $q=$pdo->prepare('SELECT id,display_name FROM users WHERE phone=:p AND is_blocked=FALSE LIMIT 1');
  $q->execute(['p'=>$phone]); $found=$q->fetch();
  if(!$found) out(['error'=>'کاربری با این شماره پیدا نشد'],404);
  out(['user'=>$found]);
 }
 if($method==='POST' && $path==='/v1/conversations') { $other=(string)(body()['user_id']??''); if($other===''||$other===$u['id']) out(['error'=>'A different user_id is required'],422); $check=db()->prepare('SELECT id FROM users WHERE id=:id AND is_blocked=FALSE'); $check->execute(['id'=>$other]); if(!$check->fetch()) out(['error'=>'کاربر مقصد پیدا نشد'],404); $pdo=db(); $pdo->beginTransaction(); $pair=[$u['id'],$other]; sort($pair,SORT_STRING); $lock=$pdo->prepare('SELECT pg_advisory_xact_lock(hashtext(:pair_key))'); $lock->execute(['pair_key'=>$pair[0].':'.$pair[1]]); $q=$pdo->prepare('SELECT c.id FROM conversations c JOIN conversation_members a ON a.conversation_id=c.id AND a.user_id=:a JOIN conversation_members b ON b.conversation_id=c.id AND b.user_id=:b LIMIT 1'); $q->execute(['a'=>$u['id'],'b'=>$other]); $row=$q->fetch(); if($row){$pdo->commit();out(['conversation_id'=>$row['id']]);} $id=$pdo->query('INSERT INTO conversations DEFAULT VALUES RETURNING id')->fetchColumn(); $q=$pdo->prepare('INSERT INTO conversation_members(conversation_id,user_id) VALUES(:c,:u)'); $q->execute(['c'=>$id,'u'=>$u['id']]); $q->execute(['c'=>$id,'u'=>$other]); $pdo->commit(); out(['conversation_id'=>$id],201); }
 if($method==='POST' && $path==='/v1/messages') { $b=body(); $conv=$b['conversation_id']??null; $room=$b['room_id']??null; $msg=trim((string)($b['body']??'')); if(($conv?1:0)+($room?1:0)!==1 || $msg==='' || mb_strlen($msg)>1000 || array_key_exists('attachment_url',$b)) out(['error'=>'Only text messages are currently supported; attachments are disabled'],422);
  if($conv){$q=db()->prepare('SELECT 1 FROM conversation_members WHERE conversation_id=:c AND user_id=:u');$q->execute(['c'=>$conv,'u'=>$u['id']]);if(!$q->fetch())out(['error'=>'Not a conversation member'],403);} else {$q=db()->prepare('SELECT 1 FROM rooms WHERE id=:r AND is_public=TRUE');$q->execute(['r'=>$room]);if(!$q->fetch())out(['error'=>'Room not found'],404);}
  $clientId=trim((string)($b['client_message_id']??'')); if($clientId!=='' && strlen($clientId)>100) out(['error'=>'Invalid client message id'],422); if($clientId!==''){$q=db()->prepare('INSERT INTO messages(sender_id,conversation_id,room_id,body,attachment_url,client_message_id) VALUES(:u,:c,:r,:b,:a,:k) ON CONFLICT (sender_id,client_message_id) WHERE client_message_id IS NOT NULL DO UPDATE SET client_message_id=EXCLUDED.client_message_id WHERE messages.conversation_id IS NOT DISTINCT FROM EXCLUDED.conversation_id AND messages.room_id IS NOT DISTINCT FROM EXCLUDED.room_id AND messages.body=EXCLUDED.body RETURNING *');$q->execute(['u'=>$u['id'],'c'=>$conv,'r'=>$room,'b'=>$msg?:null,'a'=>$b['attachment_url']??null,'k'=>$clientId]);}else{$q=db()->prepare('INSERT INTO messages(sender_id,conversation_id,room_id,body,attachment_url) VALUES(:u,:c,:r,:b,:a) RETURNING *');$q->execute(['u'=>$u['id'],'c'=>$conv,'r'=>$room,'b'=>$msg?:null,'a'=>$b['attachment_url']??null]);}$saved=$q->fetch(); if(!$saved)out(['error'=>'Client message id conflict'],409); out(['message'=>$saved],201);
 }
 if($method==='GET' && preg_match('#^/v1/(conversations|rooms)/([0-9a-f-]+)/messages$#i',$path,$m)) {
  $kind=$m[1]; $id=$m[2];
  $limit=max(1,min(100,(int)($_GET['limit']??50)));
  $beforeCreatedAt=trim((string)($_GET['before_created_at']??''));
  $beforeId=trim((string)($_GET['before_id']??''));
  $hasCursor=$beforeCreatedAt!=='' || $beforeId!=='';
  if($hasCursor) {
   $uuidPattern='/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i';
   if($beforeCreatedAt==='' || $beforeId==='' || !preg_match($uuidPattern,$beforeId) || strtotime($beforeCreatedAt)===false) out(['error'=>'Invalid message cursor'],422);
  }
  if($kind==='conversations') {
   $q=db()->prepare('SELECT 1 FROM conversation_members WHERE conversation_id=:c AND user_id=:u');
   $q->execute(['c'=>$id,'u'=>$u['id']]);
   if(!$q->fetch()) out(['error'=>'Forbidden'],403);
   $baseSql='SELECT * FROM messages WHERE conversation_id=:id';
  } else {
   $roomCheck=db()->prepare('SELECT 1 FROM rooms WHERE id=:r AND is_public=TRUE');
   $roomCheck->execute(['r'=>$id]);
   if(!$roomCheck->fetch()) out(['error'=>'Room not found'],404);
   $baseSql='SELECT * FROM messages WHERE room_id=:id';
  }
  if($hasCursor) {
   $baseSql.=' AND (created_at,id) < (CAST(:before_created_at AS timestamptz),CAST(:before_id AS uuid))';
  }
  $baseSql.=' ORDER BY created_at DESC,id DESC LIMIT :fetch_limit';
  $q=db()->prepare($baseSql);
  $q->bindValue(':id',$id,PDO::PARAM_STR);
  if($hasCursor) {
   $q->bindValue(':before_created_at',$beforeCreatedAt,PDO::PARAM_STR);
   $q->bindValue(':before_id',$beforeId,PDO::PARAM_STR);
  }
  $q->bindValue(':fetch_limit',$limit+1,PDO::PARAM_INT);
  $q->execute();
  $items=$q->fetchAll();
  $hasMore=count($items)>$limit;
  if($hasMore) array_pop($items);
  $nextCursor=null;
  if($hasMore && count($items)>0) {
   $last=$items[count($items)-1];
   $nextCursor=['created_at'=>$last['created_at'],'id'=>$last['id']];
  }
  out(['messages'=>$items,'has_more'=>$hasMore,'next_cursor'=>$nextCursor]);
 }
 if($method==='GET' && $path==='/v1/subscription') { $q=db()->prepare("SELECT plan,status,starts_at,ends_at FROM subscriptions WHERE user_id=:u ORDER BY created_at DESC LIMIT 1");$q->execute(['u'=>$u['id']]);out(['subscription'=>$q->fetch()?:['plan'=>'free','status'=>'active']]); }
 if($method==='POST' && $path==='/v1/subscription/checkout') out(['error'=>'Payment provider integration and merchant credentials are required before checkout can be enabled'],501);
 out(['error'=>'Not found'],404);
} catch(Throwable $e) { error_log((string)$e); out(['error'=>'Internal server error'],500); }
