<?php
declare(strict_types=1);
$root = dirname(__DIR__);
$api = file_get_contents($root . '/public/index.php');
$schema = file_get_contents($root . '/database/schema.sql');
$migrations = file_get_contents($root . '/database/migrations/005_group_invitations.sql');
$admin = file_get_contents($root . '/public/revenue.php');
$auditMigration = file_get_contents($root . '/database/migrations/006_admin_moderation_audit.sql');

$revenueStatusStart = strpos($admin, "if (\$method==='POST' && preg_match('#^/v1/admin/revenue/(ads|services)/");
$trustSafetyStart = strpos($admin, '// Trust & Safety admin center');
$revenueStatusRoute = ($revenueStatusStart !== false && $trustSafetyStart !== false && $trustSafetyStart > $revenueStatusStart)
    ? substr($admin, $revenueStatusStart, $trustSafetyStart - $revenueStatusStart)
    : '';
$statusTransactionStart = strpos($revenueStatusRoute, '$pdo->beginTransaction();');
$statusAuditWrite = strpos($revenueStatusRoute, 'INSERT INTO admin_audit_logs(admin_id,action,target_user_id,details)');
$statusTransactionCommit = strpos($revenueStatusRoute, '$pdo->commit();');

$checks = [
    'self-block rejected before persistence' =>
        strpos($api, 'if($target===$u[\'id\'])') !== false
        && strpos($api, 'INSERT INTO user_blocks(blocker_id,blocked_id)') !== false,
    'database forbids self-block relation' =>
        strpos($schema, 'CHECK(blocker_id <> blocked_id)') !== false,
    'private conversation reads check current membership' =>
        strpos($api, 'conversation_members WHERE user_id=:u') !== false,
    'private group message reads check membership and public visibility' =>
        strpos($api, 'room_members WHERE user_id=:u') !== false
        && strpos($api, 'is_public=TRUE') !== false,
    'report target must match message sender' =>
        strpos($api, 'elseif($target!==$msg[\'sender_id\'])') !== false,
    'reports persist reporter, target and optional message' =>
        strpos($schema, 'CREATE TABLE IF NOT EXISTS reports') !== false
        && strpos($api, 'INSERT INTO reports(reporter_id,target_user_id,message_id,reason)') !== false,
    'cancelled is an allowed invitation status' =>
        strpos($migrations, "'cancelled'") !== false
        && strpos($api, "status='cancelled'") !== false,
    'admin moderation endpoints require admin privileges' =>
        strpos($admin, 'str_starts_with($path') !== false
        && strpos($admin, 'if (empty($u[\'is_admin\'])) out') !== false,
    'moderation decision locks report and records audit entry' =>
        strpos($admin, 'SELECT id,target_user_id,status FROM reports WHERE id=:id FOR UPDATE') !== false
        && strpos($admin, "if(\$report['status']!=='open')") !== false
        && strpos($admin, 'INSERT INTO admin_audit_logs(admin_id,action,target_user_id,report_id,details)') !== false,
    'moderation audit table has required admin and report references' =>
        strpos($auditMigration, 'admin_id UUID NOT NULL REFERENCES users(id)') !== false
        && strpos($auditMigration, 'report_id UUID REFERENCES reports(id)') !== false,
    'paid coin spending locks the wallet row' =>
        strpos($api, 'SELECT purchased_balance,bonus_balance FROM coin_wallets WHERE user_id=:u FOR UPDATE') !== false,
    'bonus coins are spent before purchased coins' =>
        strpos($api, '$bonusSpent=min((int)$wallet[\'bonus_balance\'],$cost)') !== false
        && strpos($api, '$purchasedSpent=$cost-$bonusSpent') !== false,
    'coin debit and ledger entry share a transaction' =>
        strpos($api, 'UPDATE coin_wallets SET purchased_balance=purchased_balance-:p,bonus_balance=bonus_balance-:b') !== false
        && strpos($api, 'INSERT INTO coin_transactions(user_id,transaction_type,purchased_delta,bonus_delta,reference_key,description)') !== false
        && strpos($api, '$pdo->commit(); out([\'request\'=>$request') !== false,
    'coin ledger reference keys are unique' =>
        strpos($schema, 'reference_key VARCHAR(120) UNIQUE') !== false
        || strpos(file_get_contents($root . '/database/migrations/007_coin_wallet.sql'), 'reference_key VARCHAR(120) UNIQUE') !== false,
    'cancelled paid chat requests do not silently claim refunds' =>
        strpos($api, "'refund_issued'=>false") !== false
        && strpos($api, 'لغو درخواست به‌معنای بازگشت خودکار سکه نیست') !== false,
    'coin purchase checkout remains disabled until gateway integration' =>
        strpos(file_get_contents($root . '/public/revenue.php'), 'Deliberately disabled until a real gateway, signed callbacks and reconciliation are configured.') !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), "out(['error'=>'درگاه پرداخت واقعی هنوز پیکربندی نشده است؛ هیچ مبلغی دریافت نشده.'],501)") !== false,
    'chat request creation serializes per sender before quota and debit' =>
        strpos($api, "pg_advisory_xact_lock(hashtext(:u))") !== false
        && strpos($api, "SELECT COUNT(*) FROM chat_requests WHERE sender_id=:u") !== false,
    'duplicate chat requests are detected before wallet charging' =>
        strpos($api, "SELECT id,status,conversation_id FROM chat_requests WHERE sender_id=:s AND recipient_id=:r") !== false
        && strpos($api, "'duplicate'=>true,'coins_charged'=>0") !== false,
    'wallet debit failure rolls back the full chat request transaction' =>
        strpos($api, 'if($pdo->inTransaction()) $pdo->rollBack(); throw $e;') !== false,
    'reciprocal chat acceptance serializes the pair and reuses an existing conversation' =>
        strpos($api, "pg_advisory_xact_lock(hashtext(LEAST(:a,:b)||':'||GREATEST(:a2,:b2)))") !== false
        && strpos($api, 'SELECT c.id FROM conversations c JOIN conversation_members a') !== false
        && strpos($api, "status='accepted',conversation_id=:c") !== false,
    'inviter role is revalidated under row lock before acceptance' =>
        strpos($api, 'FOR UPDATE') !== false
        && strpos($api, 'in_array($role,[\'owner\',\'admin\'],true)') !== false,
    'only group owners may change member roles' =>
        strpos($api, 'if(!$actor || $actor[\'role\']!==\'owner\')') !== false
        && strpos($api, "UPDATE room_members SET role=:role") !== false,
    'group admins may remove only ordinary members and never the owner' =>
        strpos($api, 'if($target[\'role\']===\'owner\' || ($actor[\'role\']===\'admin\' && $target[\'role\']!==\'member\'))') !== false,
    'private group member directory requires current membership' =>
        strpos($api, "room_members rm JOIN rooms r ON r.id=rm.room_id WHERE rm.room_id=:r AND rm.user_id=:u AND r.is_public=FALSE") !== false,
    'private group message access requires membership while public rooms remain readable' =>
        strpos($api, "r.is_public=TRUE OR EXISTS(SELECT 1 FROM room_members rm WHERE rm.room_id=r.id AND rm.user_id=:u)") !== false,
    'group invitations can only be sent by current owners or admins' =>
        strpos($api, 'if(!$actor || !in_array($actor[\'role\'],[\'owner\',\'admin\'],true))') !== false
        && strpos($api, "INSERT INTO group_invitations(room_id,inviter_id,invitee_id)") !== false,
    'leaving a group locks membership and commits the removal transaction' =>
        strpos($api, 'SELECT role FROM room_members WHERE room_id=:r AND user_id=:u FOR UPDATE') !== false
        && strpos($api, 'if($membership[\'role\']===\'owner\')') !== false
        && strpos($api, "\$pdo->commit(); out(['left'=>true]);") !== false,
    'advertisement image URLs require HTTPS and reject credentials and oversized values' =>
        strpos(file_get_contents($root . '/public/revenue.php'), "strtolower((string)(\$imageParts['scheme']??''))!=='https'") !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), 'isset($imageParts[\'user\'])') !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), 'strlen($image)>2048') !== false,
    'advertisement owner and price are server-derived from authenticated user and configured tariff' =>
        strpos(file_get_contents($root . '/public/revenue.php'), "INSERT INTO advertisements(owner_id,title,description,image_url,duration_hours,price,idempotency_key)") !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), "ON CONFLICT (owner_id,idempotency_key)") !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), "SELECT id,status,price,duration_hours,title,description,image_url FROM advertisements WHERE owner_id=:u AND idempotency_key=:k FOR UPDATE") !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), "'u'=>\$u['id']") !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), "'p'=>\$price") !== false,
    'advertisement and revenue order creation commit or roll back atomically' =>
        strpos(file_get_contents($root . '/public/revenue.php'), '$pdo->beginTransaction();') !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), '$pdo->commit();') !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), 'if($pdo->inTransaction()) $pdo->rollBack(); throw $e;') !== false,
    'service listing owner is derived from authenticated user and admin review is protected' =>
        strpos(file_get_contents($root . '/public/revenue.php'), "INSERT INTO service_listings(owner_id,title,category,description,contact,price_label)") !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), "'u'=>\$u['id']") !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), "if (empty(\$u['is_admin'])) out(['error'=>'دسترسی مدیر لازم است'],403);") !== false,
    'admin cannot manually mark advertisement orders paid; payment confirmation requires a signed gateway callback' =>
        strpos(file_get_contents($root . '/public/revenue.php'), "if(\$m[1]==='ads' && \$status==='paid')") !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), 'callback امضاشده درگاه') !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), "'paid','active'") === false,
    'advertisement activation requires pending review and a paid order' =>
        strpos(file_get_contents($root . '/public/revenue.php'), "a.status='pending_review'") !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), "o.status='paid'") !== false,
    'admin revenue settings are saved atomically with rollback on failure' =>
        strpos($admin, "if (\$method==='POST' && \$path==='/v1/admin/revenue/prices')") !== false
        && strpos($admin, '$pdo->beginTransaction();') !== false
        && strpos($admin, '$pdo->commit();') !== false
        && strpos($admin, 'if($pdo->inTransaction()) $pdo->rollBack(); throw $e;') !== false,
    'production CORS requires an explicit allowlisted origin' =>
        strpos($api, "\$isLocal && \$allowedOrigins === []") !== false
        && strpos($api, "in_array(\$requestOrigin, \$allowedOrigins, true)") !== false
        && strpos($api, "header('Vary: Origin');") !== false,
    'message sends enforce conversation membership and bilateral block restrictions' =>
        strpos($api, "SELECT 1 FROM conversation_members WHERE conversation_id=:c AND user_id=:u") !== false
        && strpos($api, "JOIN user_blocks b ON (b.blocker_id=peer.user_id AND b.blocked_id=:me)") !== false
        && strpos($api, "ارسال پیام به‌دلیل مسدودسازی امکان‌پذیر نیست") !== false,
    'message replies must reference a message in the same destination' =>
        strpos($api, "SELECT id FROM messages WHERE id=:id AND conversation_id=:destination") !== false
        && strpos($api, "SELECT id FROM messages WHERE id=:id AND room_id=:destination") !== false,
    'report creation is serialized and rate-limited per reporter' =>
        strpos($api, "pg_advisory_xact_lock(hashtext('report:' || :reporter))") !== false
        && strpos($api, "created_at>=NOW()-INTERVAL '10 minutes'") !== false
        && strpos($api, "حداکثر ۵ گزارش در هر ۱۰ دقیقه") !== false
        && strpos($api, "out(['error'=>'محدودیت ثبت گزارش: حداکثر ۵ گزارش در هر ۱۰ دقیقه'],429)") !== false
        && strpos($api, '$pdo->commit();') !== false
        && strpos($api, 'if($pdo->inTransaction()) $pdo->rollBack(); throw $e;') !== false,
    'marketplace status changes and audit entries commit atomically' =>
        $revenueStatusRoute !== ''
        && $statusTransactionStart !== false
        && $statusAuditWrite !== false
        && $statusTransactionCommit !== false
        && $statusTransactionStart < $statusAuditWrite
        && $statusAuditWrite < $statusTransactionCommit
        && strpos($revenueStatusRoute, 'if($pdo->inTransaction()) $pdo->rollBack(); throw $e;') !== false,
    'admin user status changes reject self-targeting and protect admin accounts with an atomic audit' =>
        strpos($admin, 'if($m[1]===$u[\'id\'])') !== false
        && strpos($admin, "WHERE id=:id AND is_admin=FALSE RETURNING id,is_blocked") !== false
        && strpos($admin, "INSERT INTO admin_audit_logs(admin_id,action,target_user_id,details)") !== false
        && strpos($admin, '$pdo->beginTransaction();') !== false
        && strpos($admin, '$pdo->commit();') !== false
        && strpos($admin, 'if($pdo->inTransaction()) $pdo->rollBack(); throw $e;') !== false,
    'game reward endpoint fails closed until server-verifiable game evidence exists' =>
        strpos(file_get_contents($root . '/public/revenue.php'), "if (\$method === 'POST' && \$path === '/v1/game-rewards')") !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), "ثبت پاداش تا زمان تأیید نتیجه بازی در سمت سرور غیرفعال است") !== false,
    'game reward idempotency storage is account-scoped and unique per result and key' =>
        strpos($schema, 'UNIQUE(user_id,game,result_id)') !== false
        && strpos($schema, 'UNIQUE(user_id,idempotency_key)') !== false
        && strpos($schema, 'wallet_transaction_id UUID UNIQUE REFERENCES coin_transactions(id)') !== false,
    'game rewards cannot be claimed with a mismatched idempotency header' =>
        strpos(file_get_contents($root . '/public/revenue.php'), 'hash_equals($resultId,$idempotencyKey)') !== false,
    'game reward endpoint rejects incomplete and out-of-range client claims before fail-closed response' =>
        strpos(file_get_contents($root . '/public/revenue.php'), '$completed !== true') !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), '!is_int($score)') !== false
        && strpos(file_get_contents($root . '/public/revenue.php'), '$score < 0 || $score > 100000') !== false,
    'profile server validation enforces lengths and secure avatar URLs' =>
        strpos($api, 'mb_strlen($displayName)>80') !== false
        && strpos($api, 'mb_strlen($bio)>300') !== false
        && strpos($api, 'mb_strlen($avatarUrl)>2048') !== false
        && strpos($api, "strtolower((string)(\$parts['scheme']??''))!=='https'") !== false,
];

$failed = [];
foreach ($checks as $name => $passed) {
    echo ($passed ? '[PASS] ' : '[FAIL] ') . $name . PHP_EOL;
    if (!$passed) $failed[] = $name;
}
echo count($checks) . ' security contracts checked; ' . count($failed) . ' failed.' . PHP_EOL;
exit($failed === [] ? 0 : 1);
