<?php
declare(strict_types=1);

$dsn = getenv('GAPINO_TEST_DSN');
if (!$dsn) {
    fwrite(STDERR, "GAPINO_TEST_DSN is required.\n");
    exit(2);
}
$pdo = new PDO($dsn, getenv('PGUSER') ?: 'postgres', getenv('PGPASSWORD') ?: 'postgres', [
    PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
    PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
]);
$schema = file_get_contents(__DIR__ . '/../database/schema.sql');
if ($schema === false) {
    throw new RuntimeException('Unable to read database/schema.sql');
}
$pdo->exec($schema);

$checks = 0;
function check(bool $condition, string $message): void {
    global $checks;
    if (!$condition) {
        throw new RuntimeException('[FAIL] ' . $message);
    }
    $checks++;
    echo '[PASS] ' . $message . PHP_EOL;
}

$pdo->beginTransaction();
try {
    $suffix = bin2hex(random_bytes(5));
    $userInsert = $pdo->prepare('INSERT INTO users(phone,display_name) VALUES(:phone,:name) RETURNING id');
    $userInsert->execute(['phone' => '+1771' . $suffix, 'name' => 'Report fixture reporter']);
    $reporter = $userInsert->fetchColumn();
    $userInsert->execute(['phone' => '+1772' . $suffix, 'name' => 'Report fixture target']);
    $target = $userInsert->fetchColumn();
    $userInsert->execute(['phone' => '+1773' . $suffix, 'name' => 'Report fixture other']);
    $other = $userInsert->fetchColumn();

    $block = $pdo->prepare('INSERT INTO user_blocks(blocker_id,blocked_id) VALUES(:me,:target) ON CONFLICT DO NOTHING');
    $block->execute(['me' => $reporter, 'target' => $target]);
    $block->execute(['me' => $reporter, 'target' => $target]);
    $blockCount = $pdo->prepare('SELECT COUNT(*) FROM user_blocks WHERE blocker_id=:me AND blocked_id=:target');
    $blockCount->execute(['me' => $reporter, 'target' => $target]);
    check((int)$blockCount->fetchColumn() === 1, 'repeated block requests remain idempotent');

    $bilateral = $pdo->prepare('SELECT 1 FROM user_blocks WHERE (blocker_id=:me AND blocked_id=:target) OR (blocker_id=:target2 AND blocked_id=:me2)');
    $bilateral->execute(['me' => $reporter, 'target' => $target, 'target2' => $target, 'me2' => $reporter]);
    check((bool)$bilateral->fetchColumn(), 'a block is detected by the bilateral communication guard');

    $reverse = $pdo->prepare('INSERT INTO user_blocks(blocker_id,blocked_id) VALUES(:me,:target)');
    $reverse->execute(['me' => $target, 'target' => $other]);
    $unblock = $pdo->prepare('DELETE FROM user_blocks WHERE blocker_id=:me AND blocked_id=:target');
    $unblock->execute(['me' => $reporter, 'target' => $target]);
    $reverseCount = $pdo->prepare('SELECT COUNT(*) FROM user_blocks WHERE blocker_id=:me AND blocked_id=:target');
    $reverseCount->execute(['me' => $target, 'target' => $other]);
    check((int)$reverseCount->fetchColumn() === 1, 'unblocking one account cannot remove another account block');

    $pdo->exec('SAVEPOINT self_block_rejection');
    $selfBlockRejected = false;
    try {
        $block->execute(['me' => $reporter, 'target' => $reporter]);
    } catch (PDOException $e) {
        $selfBlockRejected = true;
        $pdo->exec('ROLLBACK TO SAVEPOINT self_block_rejection');
    }
    $pdo->exec('RELEASE SAVEPOINT self_block_rejection');
    check($selfBlockRejected, 'database constraint rejects self-block even if application validation is bypassed');

    $conversation = $pdo->query('INSERT INTO conversations DEFAULT VALUES RETURNING id')->fetchColumn();
    $pdo->prepare('INSERT INTO conversation_members(conversation_id,user_id) VALUES(:c,:u),(:c2,:u2)')
        ->execute(['c' => $conversation, 'u' => $reporter, 'c2' => $conversation, 'u2' => $target]);
    $message = $pdo->prepare('INSERT INTO messages(sender_id,conversation_id,body) VALUES(:sender,:conversation,:body) RETURNING id');
    $message->execute(['sender' => $target, 'conversation' => $conversation, 'body' => 'Report integration fixture']);
    $messageId = $message->fetchColumn();

    $report = $pdo->prepare('INSERT INTO reports(reporter_id,target_user_id,message_id,reason) VALUES(:reporter,:target,:message,:reason) RETURNING id,status');
    $report->execute(['reporter' => $reporter, 'target' => $target, 'message' => $messageId, 'reason' => 'Integration fixture report']);
    $reportRow = $report->fetch();
    check($reportRow['status'] === 'open' && $reportRow['id'] !== null, 'report persists reporter, target, message and initial open status');

    $recent = $pdo->prepare("SELECT COUNT(*) FROM reports WHERE reporter_id=:reporter AND created_at>=NOW()-INTERVAL '10 minutes'");
    for ($i = 0; $i < 4; $i++) {
        $report->execute(['reporter' => $reporter, 'target' => $other, 'message' => null, 'reason' => 'Rate limit fixture ' . $i]);
    }
    $recent->execute(['reporter' => $reporter]);
    check((int)$recent->fetchColumn() === 5, 'report rate-limit query counts the five recent reports for the same reporter');

    $pdo->rollBack();
    echo $checks . ' report and block PostgreSQL integration checks passed; fixture transaction rolled back.\n';
} catch (Throwable $e) {
    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }
    fwrite(STDERR, $e->getMessage() . PHP_EOL);
    exit(1);
}
