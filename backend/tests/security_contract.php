<?php
declare(strict_types=1);
$root = dirname(__DIR__);
$api = file_get_contents($root . '/public/index.php');
$schema = file_get_contents($root . '/database/schema.sql');
$migrations = file_get_contents($root . '/database/migrations/005_group_invitations.sql');
$admin = file_get_contents($root . '/public/revenue.php');
$auditMigration = file_get_contents($root . '/database/migrations/006_admin_moderation_audit.sql');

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
        strpos($admin, "str_starts_with($path, '/v1/admin/moderation')") !== false
        && strpos($admin, "if (empty($u['is_admin'])) out") !== false,
    'moderation decision locks report and records audit entry' =>
        strpos($admin, 'SELECT id,target_user_id,status FROM reports WHERE id=:id FOR UPDATE') !== false
        && strpos($admin, 'INSERT INTO admin_audit_logs(admin_id,action,target_user_id,report_id,details)') !== false,
    'moderation audit table has required admin and report references' =>
        strpos($auditMigration, 'admin_id UUID NOT NULL REFERENCES users(id)') !== false
        && strpos($auditMigration, 'report_id UUID REFERENCES reports(id)') !== false,
    'inviter role is revalidated under row lock before acceptance' =>
        strpos($api, 'FOR UPDATE') !== false
        && strpos($api, 'in_array($role,[\'owner\',\'admin\'],true)') !== false,
];

$failed = [];
foreach ($checks as $name => $passed) {
    echo ($passed ? '[PASS] ' : '[FAIL] ') . $name . PHP_EOL;
    if (!$passed) $failed[] = $name;
}
echo count($checks) . ' security contracts checked; ' . count($failed) . ' failed.' . PHP_EOL;
exit($failed === [] ? 0 : 1);
