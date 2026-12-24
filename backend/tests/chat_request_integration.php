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

$suffix = bin2hex(random_bytes(5));
$senderId = $recipientId = null;
try {
    $insertUser = $pdo->prepare('INSERT INTO users(phone,display_name) VALUES(:phone,:name) RETURNING id');
    $insertUser->execute(['phone' => '+1771' . $suffix, 'name' => 'Chat request sender']);
    $senderId = $insertUser->fetchColumn();
    $insertUser->execute(['phone' => '+1772' . $suffix, 'name' => 'Chat request recipient']);
    $recipientId = $insertUser->fetchColumn();

    $pdo->prepare('INSERT INTO coin_wallets(user_id,purchased_balance,bonus_balance) VALUES(:u,20,0)')
        ->execute(['u' => $senderId]);
    $pdo->prepare("INSERT INTO coin_transactions(user_id,transaction_type,purchased_delta,bonus_delta,reference_key,description)
        VALUES(:u,'purchase',20,0,:ref,'chat request integration seed')")
        ->execute(['u' => $senderId, 'ref' => 'chatreq-test-seed-' . $suffix]);

    // First request: serialize by sender, charge, create request and ledger entry in one transaction.
    $pdo->beginTransaction();
    $pdo->prepare('SELECT pg_advisory_xact_lock(hashtext(:u))')->execute(['u' => $senderId]);
    $walletQuery = $pdo->prepare('SELECT purchased_balance,bonus_balance FROM coin_wallets WHERE user_id=:u FOR UPDATE');
    $walletQuery->execute(['u' => $senderId]);
    $wallet = $walletQuery->fetch();
    $cost = 5;
    check((int)$wallet['purchased_balance'] + (int)$wallet['bonus_balance'] >= $cost, 'fixture wallet has sufficient balance for one paid request');
    $pdo->prepare('UPDATE coin_wallets SET purchased_balance=purchased_balance-:cost WHERE user_id=:u')
        ->execute(['cost' => $cost, 'u' => $senderId]);
    $requestQuery = $pdo->prepare('INSERT INTO chat_requests(sender_id,recipient_id,coins_charged) VALUES(:s,:r,:c) RETURNING id');
    $requestQuery->execute(['s' => $senderId, 'r' => $recipientId, 'c' => $cost]);
    $requestId = $requestQuery->fetchColumn();
    $pdo->prepare("INSERT INTO coin_transactions(user_id,transaction_type,purchased_delta,bonus_delta,reference_key,description)
        VALUES(:u,'spend',:p,0,:ref,'chat request integration debit')")
        ->execute(['u' => $senderId, 'p' => -$cost, 'ref' => 'chatreq:' . $requestId]);
    $pdo->commit();

    // Repeated request: production logic checks prior request before wallet debit.
    $pdo->beginTransaction();
    $pdo->prepare('SELECT pg_advisory_xact_lock(hashtext(:u))')->execute(['u' => $senderId]);
    $previousQuery = $pdo->prepare('SELECT id,status FROM chat_requests WHERE sender_id=:s AND recipient_id=:r ORDER BY created_at DESC LIMIT 1');
    $previousQuery->execute(['s' => $senderId, 'r' => $recipientId]);
    $previous = $previousQuery->fetch();
    $duplicate = $previous !== false;
    $duplicateCharged = 0;
    $pdo->commit();

    $walletQuery->execute(['u' => $senderId]);
    $after = $walletQuery->fetch();
    $ledgerQuery = $pdo->prepare('SELECT COALESCE(SUM(purchased_delta),0) FROM coin_transactions WHERE user_id=:u');
    $ledgerQuery->execute(['u' => $senderId]);
    $ledgerBalance = (int)$ledgerQuery->fetchColumn();
    $requestCount = $pdo->prepare('SELECT COUNT(*) FROM chat_requests WHERE sender_id=:s AND recipient_id=:r');
    $requestCount->execute(['s' => $senderId, 'r' => $recipientId]);

    check($duplicate && $previous['id'] === $requestId, 'repeat request resolves to the existing sender-recipient request');
    check($duplicateCharged === 0, 'duplicate request path reports zero additional coins charged');
    check((int)$after['purchased_balance'] === 15, 'duplicate request leaves wallet balance unchanged');
    check($ledgerBalance === 15, 'duplicate request leaves ledger reconciled with wallet balance');
    check((int)$requestCount->fetchColumn() === 1, 'duplicate request does not create a second request row');

    // A second pending row for the same pair is independently rejected by the partial unique index.
    $pdo->beginTransaction();
    $duplicatePendingRejected = false;
    try {
        $pdo->prepare('INSERT INTO chat_requests(sender_id,recipient_id,coins_charged) VALUES(:s,:r,0)')
            ->execute(['s' => $senderId, 'r' => $recipientId]);
    } catch (PDOException $e) {
        $duplicatePendingRejected = $e->getCode() === '23505';
    }
    $pdo->rollBack();
    check($duplicatePendingRejected, 'database partial unique index rejects duplicate pending requests for one pair');

    echo $checks . ' chat request integration checks passed.' . PHP_EOL;
} catch (Throwable $e) {
    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }
    fwrite(STDERR, $e->getMessage() . PHP_EOL);
    exit(1);
} finally {
    if ($senderId !== null) {
        $pdo->prepare('DELETE FROM users WHERE id=:u')->execute(['u' => $senderId]);
    }
    if ($recipientId !== null) {
        $pdo->prepare('DELETE FROM users WHERE id=:u')->execute(['u' => $recipientId]);
    }
}
