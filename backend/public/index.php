<?php
declare(strict_types=1);
require dirname(__DIR__) . '/vendor/autoload.php';
use Dotenv\Dotenv;
use Firebase\JWT\JWT;
use Firebase\JWT\Key;

$base = dirname(__DIR__);
if (file_exists($base.'/.env')) Dotenv::createImmutable($base)->safeLoad();
header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: '.($_ENV['CORS_ORIGIN'] ?? '*'));
header('Access-Control-Allow-Headers: Authorization, Content-Type');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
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
 $q=db()->prepare('SELECT id,phone,display_name,is_admin,is_blocked FROM users WHERE id=:id'); $q->execute(['id'=>$c['sub']??'']); $u=$q->fetch();
 if(!$u || $u['is_blocked']) out(['error'=>'Account unavailable'],403); return $u;
}
$method=$_SERVER['REQUEST_METHOD']; $path=parse_url($_SERVER['REQUEST_URI'],PHP_URL_PATH);
try {
 if($method==='GET' && $path==='/health') out(['ok'=>true,'service'=>'gapino-api']);
 if($method==='POST' && $path==='/v1/auth/request-otp') {
  $b=body(); $phone=trim((string)($b['phone']??'')); if(!preg_match('/^\+?[0-9]{10,15}$/',$phone)) out(['error'=>'Invalid phone number'],422);
  $recent=db()->prepare("SELECT COUNT(*) FROM otp_codes WHERE phone=:p AND created_at>NOW()-INTERVAL '15 minutes'"); $recent->execute(['p'=>$phone]); if((int)$recent->fetchColumn()>=3) out(['error'=>'Too many code requests. Try again later.'],429);
  $code=(string)random_int(100000,999999); $ttl=max(60,(int)($_ENV['OTP_TTL_SECONDS']??300));
  db()->prepare('INSERT INTO otp_codes(phone,code_hash,expires_at) VALUES(:p,:h,NOW()+(:ttl || \' seconds\')::interval)')->execute(['p'=>$phone,'h'=>password_hash($code,PASSWORD_DEFAULT),'ttl'=>$ttl]);
  // SMS delivery must be connected to a real provider before production use.
  if(($_ENV['APP_ENV']??'production')==='local') out(['message'=>'Local development OTP created','debug_code'=>$code]);
  if(empty($_ENV['SMS_PROVIDER_URL']) || empty($_ENV['SMS_PROVIDER_TOKEN'])) out(['error'=>'SMS provider is not configured'],503);
  $ch=curl_init($_ENV['SMS_PROVIDER_URL']); curl_setopt_array($ch,[CURLOPT_POST=>true,CURLOPT_RETURNTRANSFER=>true,CURLOPT_HTTPHEADER=>['Authorization: Bearer '.$_ENV['SMS_PROVIDER_TOKEN'],'Content-Type: application/json'],CURLOPT_POSTFIELDS=>json_encode(['to'=>$phone,'code'=>$code,'sender'=>$_ENV['SMS_SENDER']??''])]); $res=curl_exec($ch); $status=(int)curl_getinfo($ch,CURLINFO_HTTP_CODE); curl_close($ch);
  if($res===false || $status>=300) out(['error'=>'SMS delivery failed'],502); out(['message'=>'Verification code sent']);
 }
 if($method==='POST' && $path==='/v1/auth/verify-otp') {
  $b=body(); $phone=trim((string)($b['phone']??'')); $code=(string)($b['code']??'');
  $q=db()->prepare('SELECT * FROM otp_codes WHERE phone=:p AND consumed_at IS NULL AND expires_at>NOW() ORDER BY id DESC LIMIT 1'); $q->execute(['p'=>$phone]); $otp=$q->fetch();
  if(!$otp || (int)$otp['attempts']>=5 || !password_verify($code,$otp['code_hash'])) { if($otp) { db()->prepare('UPDATE otp_codes SET attempts=attempts+1, consumed_at=CASE WHEN attempts+1>=5 THEN NOW() ELSE consumed_at END WHERE id=:id')->execute(['id'=>$otp['id']]); } out(['error'=>'Invalid or expired verification code'],422); }
  db()->prepare('UPDATE otp_codes SET consumed_at=NOW() WHERE id=:id')->execute(['id'=>$otp['id']]);
  $q=db()->prepare('INSERT INTO users(phone) VALUES(:p) ON CONFLICT(phone) DO UPDATE SET updated_at=NOW() RETURNING id,phone,display_name,is_admin,is_blocked'); $q->execute(['p'=>$phone]); $u=$q->fetch(); if($u['is_blocked']) out(['error'=>'Account blocked'],403);
  out(['token'=>tokenFor($u),'user'=>$u]);
 }

 if($method==='GET' && $path==='/v1/news') {
  $q=db()->query('SELECT id,title,content,image_url,created_at,updated_at FROM news WHERE is_published=TRUE ORDER BY created_at DESC LIMIT 100');
  out(['news'=>$q->fetchAll()]);
 }
\n $u=auth();

 if(str_starts_with($path,'/v1/admin/news')) {
  if(!$u['is_admin']) out(['error'=>'Administrator access required'],403);
  if($method==='POST' && $path==='/v1/admin/news') {
   $b=body(); $title=trim((string)($b['title']??'')); $content=trim((string)($b['content']??'')); $image=trim((string)($b['image_url']??''));
   if($title==='' || mb_strlen($title)>180 || $content==='') out(['error'=>'عنوان و متن خبر الزامی است؛ عنوان حداکثر ۱۸۰ نویسه'],422);
   if($image!=='' && !filter_var($image,FILTER_VALIDATE_URL)) out(['error'=>'نشانی تصویر معتبر نیست'],422);
   $q=db()->prepare('INSERT INTO news(title,content,image_url,author_id,is_published) VALUES(:t,:c,:i,:a,TRUE) RETURNING id,title,content,image_url,created_at');
   $q->execute(['t'=>$title,'c'=>$content,'i'=>$image?:null,'a'=>$u['id']]); out(['news'=>$q->fetch()],201);
  }
  if($method==='POST' && preg_match('#^/v1/admin/news/([0-9a-f-]+)/update$#i',$path,$m)) {
   $b=body(); $title=trim((string)($b['title']??'')); $content=trim((string)($b['content']??'')); $image=trim((string)($b['image_url']??''));
   if($title==='' || mb_strlen($title)>180 || $content==='') out(['error'=>'عنوان و متن خبر الزامی است'],422);
   if($image!=='' && !filter_var($image,FILTER_VALIDATE_URL)) out(['error'=>'نشانی تصویر معتبر نیست'],422);
   $q=db()->prepare('UPDATE news SET title=:t,content=:c,image_url=:i,updated_at=NOW() WHERE id=:id RETURNING id');
   $q->execute(['t'=>$title,'c'=>$content,'i'=>$image?:null,'id'=>$m[1]]); if(!$q->fetch()) out(['error'=>'خبر پیدا نشد'],404); out(['ok'=>true]);
  }
  if($method==='POST' && preg_match('#^/v1/admin/news/([0-9a-f-]+)/delete$#i',$path,$m)) {
   $q=db()->prepare('DELETE FROM news WHERE id=:id RETURNING id'); $q->execute(['id'=>$m[1]]);
   if(!$q->fetch()) out(['error'=>'خبر پیدا نشد'],404); out(['ok'=>true]);
  }
 }
\n if($method==='GET' && $path==='/v1/me') out(['user'=>$u]);
 if($method==='POST' && $path==='/v1/rooms') { $b=body(); $title=trim((string)($b['title']??'')); if($title===''||mb_strlen($title)>100) out(['error'=>'Room title required (max 100)'],422); $q=db()->prepare('INSERT INTO rooms(title,description,created_by) VALUES(:t,:d,:u) RETURNING *'); $q->execute(['t'=>$title,'d'=>substr((string)($b['description']??''),0,500),'u'=>$u['id']]); out(['room'=>$q->fetch()],201); }
 if($method==='GET' && $path==='/v1/rooms') { $q=db()->query('SELECT id,title,description,created_at FROM rooms WHERE is_public=TRUE ORDER BY created_at DESC LIMIT 100'); out(['rooms'=>$q->fetchAll()]); }
 if($method==='GET' && $path==='/v1/users/lookup') {
  $phone=trim((string)($_GET['phone']??''));
  if(!preg_match('/^\+?[0-9]{10,15}$/',$phone)) out(['error'=>'شماره موبایل معتبر نیست'],422);
  $q=db()->prepare('SELECT id,display_name FROM users WHERE phone=:p AND is_blocked=FALSE LIMIT 1');
  $q->execute(['p'=>$phone]); $found=$q->fetch();
  if(!$found) out(['error'=>'کاربری با این شماره پیدا نشد'],404);
  out(['user'=>$found]);
 }
 if($method==='POST' && $path==='/v1/conversations') { $other=(string)(body()['user_id']??''); if($other===''||$other===$u['id']) out(['error'=>'A different user_id is required'],422); $check=db()->prepare('SELECT id FROM users WHERE id=:id AND is_blocked=FALSE'); $check->execute(['id'=>$other]); if(!$check->fetch()) out(['error'=>'کاربر مقصد پیدا نشد'],404); $pdo=db(); $pdo->beginTransaction(); $q=$pdo->prepare('SELECT c.id FROM conversations c JOIN conversation_members a ON a.conversation_id=c.id AND a.user_id=:a JOIN conversation_members b ON b.conversation_id=c.id AND b.user_id=:b LIMIT 1'); $q->execute(['a'=>$u['id'],'b'=>$other]); $row=$q->fetch(); if($row){$pdo->commit();out(['conversation_id'=>$row['id']]);} $id=$pdo->query('INSERT INTO conversations DEFAULT VALUES RETURNING id')->fetchColumn(); $q=$pdo->prepare('INSERT INTO conversation_members(conversation_id,user_id) VALUES(:c,:u)'); $q->execute(['c'=>$id,'u'=>$u['id']]); $q->execute(['c'=>$id,'u'=>$other]); $pdo->commit(); out(['conversation_id'=>$id],201); }
 if($method==='POST' && $path==='/v1/messages') { $b=body(); $conv=$b['conversation_id']??null; $room=$b['room_id']??null; $msg=trim((string)($b['body']??'')); if(($conv?1:0)+($room?1:0)!==1 || ($msg==='' && empty($b['attachment_url'])) || mb_strlen($msg)>5000) out(['error'=>'Provide one destination and a message or attachment'],422);
  if($conv){$q=db()->prepare('SELECT 1 FROM conversation_members WHERE conversation_id=:c AND user_id=:u');$q->execute(['c'=>$conv,'u'=>$u['id']]);if(!$q->fetch())out(['error'=>'Not a conversation member'],403);} else {$q=db()->prepare('SELECT 1 FROM rooms WHERE id=:r AND is_public=TRUE');$q->execute(['r'=>$room]);if(!$q->fetch())out(['error'=>'Room not found'],404);}
  $clientId=trim((string)($b['client_message_id']??'')); if($clientId!=='' && strlen($clientId)>100) out(['error'=>'Invalid client message id'],422); if($clientId!==''){$q=db()->prepare('INSERT INTO messages(sender_id,conversation_id,room_id,body,attachment_url,client_message_id) VALUES(:u,:c,:r,:b,:a,:k) ON CONFLICT (sender_id,client_message_id) WHERE client_message_id IS NOT NULL DO UPDATE SET client_message_id=EXCLUDED.client_message_id RETURNING *');$q->execute(['u'=>$u['id'],'c'=>$conv,'r'=>$room,'b'=>$msg?:null,'a'=>$b['attachment_url']??null,'k'=>$clientId]);}else{$q=db()->prepare('INSERT INTO messages(sender_id,conversation_id,room_id,body,attachment_url) VALUES(:u,:c,:r,:b,:a) RETURNING *');$q->execute(['u'=>$u['id'],'c'=>$conv,'r'=>$room,'b'=>$msg?:null,'a'=>$b['attachment_url']??null]);}out(['message'=>$q->fetch()],201);
 }
 if($method==='GET' && preg_match('#^/v1/(conversations|rooms)/([0-9a-f-]+)/messages$#i',$path,$m)) { $kind=$m[1];$id=$m[2]; if($kind==='conversations'){$q=db()->prepare('SELECT 1 FROM conversation_members WHERE conversation_id=:c AND user_id=:u');$q->execute(['c'=>$id,'u'=>$u['id']]);if(!$q->fetch())out(['error'=>'Forbidden'],403);$sql='SELECT * FROM messages WHERE conversation_id=:id ORDER BY created_at DESC LIMIT 100';}else{$sql='SELECT * FROM messages WHERE room_id=:id ORDER BY created_at DESC LIMIT 100';} $q=db()->prepare($sql);$q->execute(['id'=>$id]);out(['messages'=>$q->fetchAll()]); }
 if($method==='GET' && $path==='/v1/subscription') { $q=db()->prepare("SELECT plan,status,starts_at,ends_at FROM subscriptions WHERE user_id=:u ORDER BY created_at DESC LIMIT 1");$q->execute(['u'=>$u['id']]);out(['subscription'=>$q->fetch()?:['plan'=>'free','status'=>'active']]); }
 if($method==='POST' && $path==='/v1/subscription/checkout') out(['error'=>'Payment provider integration and merchant credentials are required before checkout can be enabled'],501);
 out(['error'=>'Not found'],404);
} catch(Throwable $e) { error_log((string)$e); out(['error'=>'Internal server error'],500); }
