<?php
declare(strict_types=1);

/**
 * Static security regression contracts for routes whose authorization depends
 * on PostgreSQL state. These checks complement (but do not replace) DB-backed
 * integration tests.
 */
$root = dirname(__DIR__);
$api = file_get_contents($root . '/public/index.php');
$schema = file_get_contents($root . '/database/schema.sql');
$migrations = file_get_contents($root . '/database/migrations/005_group_invitations.sql');

$checks = [
    'self-block rejected before persistence' =>
        preg_match("/if\\(\\$target===\\$u\\['id'\\]\\) out\\(\\['error'=>[^\\n]+,422\\);/", $api) === 1
        && strpos($api, "INSERT INTO user_blocks(blocker_id,blocked_id)") !== false,
    'block relation prevents self-reference at database level' =>
        strpos($schema, 'CHECK(blocker_id <> blocked_id)') !== false,
    'private conversation reads require membership' =>
        preg_match('/conversation_members[^;]+user_id=:u/s', $api) === 1,
    'private group message reads require membership or public room' =>
        preg_match('/room_members[^;]+user_id=:u/s', $api) === 1
        && strpos($api, 'is_public=TRUE') !== false,
    'report message sender must match reported user' =>
        strpos($api, "elseif($target!==$msg['sender_id'])") !== false,
    'reports are persisted with reporter, target and optional message' =>
        strpos($schema, 'CREATE TABLE IF NOT EXISTS reports') !== false
        && strpos($api, 'INSERT INTO reports(reporter_id,target_user_id,message_id,reason)') !== false,
    'group invitation status constraint supports cancelled state' =>
        strpos($migrations, "'cancelled'") !== false
        && strpos($api, "status='cancelled'") !== false,
    'inviter role is revalidated during invitation acceptance' =>
        strpos($api, 'FOR UPDATE') !== false
        && strpos($api, "inviter_role") !== false,
];

$failed = [];
foreach ($checks as $name => $passed) {
    echo ($passed ? '[PASS] ' : '[FAIL] ') . $name . PHP_EOL;
    if (!$passed) $failed[] = $name;
}
echo count($checks) . ' security contracts checked; ' . count($failed) . ' failed.' . PHP_EOL;
exit($failed === [] ? 0 : 1);
