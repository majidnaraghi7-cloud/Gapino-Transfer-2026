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
    $insertUser = $pdo->prepare(
        'INSERT INTO users(phone,display_name) VALUES(:phone,:name) RETURNING id'
    );
    $insertUser->execute(['phone' => '+1555' . $suffix, 'name' => 'Wallet test']);
    $userId = $insertUser->fetchColumn();

    $pdo->prepare('INSERT INTO coin_wallets(user_id,purchased_balance,bonus_balance) VALUES(:u,100,20)')
        ->execute(['u' => $userId]);
    $pdo->prepare("INSERT INTO coin_transactions(user_id,transaction_type,purchased_delta,bonus_delta,reference_key,description)
        VALUES(:u,'purchase',100,0,:ref,'wallet integration seed')")
        ->execute(['u' => $userId, 'ref' => 'wallet-test-seed-' . $suffix]);
    $pdo->prepare("INSERT INTO coin_transactions(user_id,transaction_type,purchased_delta,bonus_delta,reference_key,description)
        VALUES(:u,'bonus',0,20,:ref,'wallet integration bonus')")
        ->execute(['u' => $userId, 'ref' => 'wallet-test-bonus-' . $suffix]);

    $pdo->prepare('SELECT user_id FROM coin_wallets WHERE user_id=:u FOR UPDATE')->execute(['u' => $userId]);
    $walletQuery = $pdo->prepare('SELECT purchased_balance,bonus_balance FROM coin_wallets WHERE user_id=:u');
    $walletQuery->execute(['u' => $userId]);
    $wallet = $walletQuery->fetch();
    $cost = 15;
    $bonusSpent = min((int)$wallet['bonus_balance'], $cost);
    $purchasedSpent = $cost - $bonusSpent;
    $pdo->prepare('UPDATE coin_wallets SET purchased_balance=purchased_balance-:p,bonus_balance=bonus_balance-:b WHERE user_id=:u')
        ->execute(['p' => $purchasedSpent, 'b' => $bonusSpent, 'u' => $userId]);
    $pdo->prepare("INSERT INTO coin_transactions(user_id,transaction_type,purchased_delta,bonus_delta,reference_key,description)
        VALUES(:u,'spend',:p,:b,:ref,'wallet integration spend')")
        ->execute([
            'u' => $userId,
            'p' => -$purchasedSpent,
            'b' => -$bonusSpent,
            'ref' => 'wallet-test-spend-' . $suffix,
        ]);

    $ledger = $pdo->prepare('SELECT COALESCE(SUM(purchased_delta),0) AS purchased, COALESCE(SUM(bonus_delta),0) AS bonus FROM coin_transactions WHERE user_id=:u');
    $ledger->execute(['u' => $userId]);
    $totals = $ledger->fetch();
    $walletQuery->execute(['u' => $userId]);
    $after = $walletQuery->fetch();
    check((int)$after['purchased_balance'] === 100 && (int)$after['bonus_balance'] === 5, 'bonus balance is consumed before purchased balance');
    check((int)$totals['purchased'] === (int)$after['purchased_balance']
        && (int)$totals['bonus'] === (int)$after['bonus_balance'], 'wallet balances reconcile exactly with the transaction ledger');

    $pdo->exec('SAVEPOINT duplicate_reference');
    $duplicateRejected = false;
    try {
        $pdo->prepare("INSERT INTO coin_transactions(user_id,transaction_type,purchased_delta,bonus_delta,reference_key,description)
            VALUES(:u,'spend',-1,0,:ref,'duplicate reference test')")
            ->execute(['u' => $userId, 'ref' => 'wallet-test-spend-' . $suffix]);
    } catch (PDOException $e) {
        $duplicateRejected = $e->getCode() === '23505';
    }
    $pdo->exec('ROLLBACK TO SAVEPOINT duplicate_reference');
    check($duplicateRejected, 'duplicate ledger reference is rejected by the database unique constraint');

    $pdo->exec('SAVEPOINT negative_balance');
    $negativeRejected = false;
    try {
        $pdo->prepare('UPDATE coin_wallets SET bonus_balance=-1 WHERE user_id=:u')->execute(['u' => $userId]);
    } catch (PDOException $e) {
        $negativeRejected = $e->getCode() === '23514';
    }
    $pdo->exec('ROLLBACK TO SAVEPOINT negative_balance');
    check($negativeRejected, 'database constraint rejects a negative wallet balance');

    $pdo->rollBack();
    echo $checks . ' wallet integration checks passed; fixture transaction rolled back.' . PHP_EOL;
} catch (Throwable $e) {
    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }
    fwrite(STDERR, $e->getMessage() . PHP_EOL);
    exit(1);
}


// Exercise a real row-lock conflict with two independent PostgreSQL connections.
// The fixture is committed only to the disposable CI database and is deleted below.
$raceSuffix = bin2hex(random_bytes(5));
$raceUserId = null;
try {
    $seed = $pdo->prepare('INSERT INTO users(phone,display_name) VALUES(:phone,:name) RETURNING id');
    $seed->execute(['phone' => '+1666' . $raceSuffix, 'name' => 'Wallet concurrency test']);
    $raceUserId = $seed->fetchColumn();
    $pdo->prepare('INSERT INTO coin_wallets(user_id,purchased_balance,bonus_balance) VALUES(:u,10,0)')
        ->execute(['u' => $raceUserId]);
    $pdo->prepare("INSERT INTO coin_transactions(user_id,transaction_type,purchased_delta,bonus_delta,reference_key,description)
        VALUES(:u,'purchase',10,0,:ref,'concurrency fixture')")
        ->execute(['u' => $raceUserId, 'ref' => 'wallet-race-seed-' . $raceSuffix]);

    $second = new PDO($dsn, getenv('PGUSER') ?: 'postgres', getenv('PGPASSWORD') ?: 'postgres', [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
    ]);

    // Connection A obtains the wallet lock first.
    $pdo->beginTransaction();
    $lockA = $pdo->prepare('SELECT purchased_balance,bonus_balance FROM coin_wallets WHERE user_id=:u FOR UPDATE');
    $lockA->execute(['u' => $raceUserId]);
    $balanceA = $lockA->fetch();

    // Connection B must not be able to acquire the same row while A owns it.
    $second->beginTransaction();
    $lockConflict = false;
    try {
        $lockB = $second->prepare('SELECT purchased_balance FROM coin_wallets WHERE user_id=:u FOR UPDATE NOWAIT');
        $lockB->execute(['u' => $raceUserId]);
    } catch (PDOException $e) {
        $lockConflict = $e->getCode() === '55P03';
    } finally {
        if ($second->inTransaction()) {
            $second->rollBack();
        }
    }
    check($lockConflict, 'a second database connection cannot concurrently lock the same wallet row');

    // A spends seven coins and commits the wallet update and ledger row atomically.
    if ((int)$balanceA['purchased_balance'] < 7) {
        throw new RuntimeException('Concurrency fixture unexpectedly lacks funds.');
    }
    $pdo->prepare('UPDATE coin_wallets SET purchased_balance=purchased_balance-7,updated_at=NOW() WHERE user_id=:u')
        ->execute(['u' => $raceUserId]);
    $pdo->prepare("INSERT INTO coin_transactions(user_id,transaction_type,purchased_delta,bonus_delta,reference_key,description)
        VALUES(:u,'spend',-7,0,:ref,'concurrency spend')")
        ->execute(['u' => $raceUserId, 'ref' => 'wallet-race-spend-' . $raceSuffix]);
    $pdo->commit();

    // B retries after A commits and must observe the committed balance, not the stale 10.
    $second->beginTransaction();
    $lockB = $second->prepare('SELECT purchased_balance FROM coin_wallets WHERE user_id=:u FOR UPDATE');
    $lockB->execute(['u' => $raceUserId]);
    $balanceB = (int)$lockB->fetchColumn();
    $secondDebitRejected = $balanceB < 7;
    if (!$secondDebitRejected) {
        $second->prepare('UPDATE coin_wallets SET purchased_balance=purchased_balance-7,updated_at=NOW() WHERE user_id=:u')
            ->execute(['u' => $raceUserId]);
        $second->prepare("INSERT INTO coin_transactions(user_id,transaction_type,purchased_delta,bonus_delta,reference_key,description)
            VALUES(:u,'spend',-7,0,:ref,'second concurrency spend')")
            ->execute(['u' => $raceUserId, 'ref' => 'wallet-race-second-spend-' . $raceSuffix]);
    }
    $second->commit();
    check($balanceB === 3, 'a waiting connection observes the committed wallet balance before a second debit');
    check($secondDebitRejected, 'a second concurrent spend is rejected when the committed balance is insufficient');

    $ledger = $pdo->prepare('SELECT COALESCE(SUM(purchased_delta),0) FROM coin_transactions WHERE user_id=:u');
    $ledger->execute(['u' => $raceUserId]);
    $finalBalance = $pdo->prepare('SELECT purchased_balance FROM coin_wallets WHERE user_id=:u');
    $finalBalance->execute(['u' => $raceUserId]);
    check((int)$ledger->fetchColumn() === (int)$finalBalance->fetchColumn(), 'concurrent wallet update remains reconciled with the ledger');
} catch (Throwable $e) {
    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }
    if (isset($second) && $second instanceof PDO && $second->inTransaction()) {
        $second->rollBack();
    }
    throw $e;
} finally {
    if ($raceUserId !== null) {
        $pdo->prepare('DELETE FROM users WHERE id=:u')->execute(['u' => $raceUserId]);
    }
}
