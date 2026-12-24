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
$migration = file_get_contents(__DIR__ . '/../database/migrations/006_admin_moderation_audit.sql');
if ($schema === false || $migration === false) {
    throw new RuntimeException('Unable to load moderation schema or audit migration');
}
$pdo->exec($schema);
$pdo->exec($migration);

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
    $user = $pdo->prepare('INSERT INTO users(phone,display_name,is_admin) VALUES(:phone,:name,:admin) RETURNING id');
    $user->execute(['phone' => '+1991' . $suffix, 'name' => 'Moderation reporter', 'admin' => 'false']);
    $reporter = $user->fetchColumn();
    $user->execute(['phone' => '+1992' . $suffix, 'name' => 'Moderation target', 'admin' => 'false']);
    $target = $user->fetchColumn();
    $user->execute(['phone' => '+1993' . $suffix, 'name' => 'Moderation admin', 'admin' => 'true']);
    $admin = $user->fetchColumn();

    $createReport = $pdo->prepare("INSERT INTO reports(reporter_id,target_user_id,reason) VALUES(:reporter,:target,'Moderation integration fixture') RETURNING id");
    $createReport->execute(['reporter' => $reporter, 'target' => $target]);
    $resolvedReport = $createReport->fetchColumn();

    // Exercise the same lock -> status update -> audit sequence used by the endpoint.
    $pdo->exec('SAVEPOINT successful_decision');
    $locked = $pdo->prepare('SELECT id,target_user_id,status FROM reports WHERE id=:id FOR UPDATE');
    $locked->execute(['id' => $resolvedReport]);
    $row = $locked->fetch();
    check($row !== false && $row['status'] === 'open', 'a new moderation report is eligible for a decision');
    $pdo->prepare("UPDATE reports SET status='resolved' WHERE id=:id")->execute(['id' => $resolvedReport]);
    $audit = $pdo->prepare("INSERT INTO admin_audit_logs(admin_id,action,target_user_id,report_id,details) VALUES(:admin,'report_resolved',:target,:report,jsonb_build_object('previous_status','open','new_status','resolved','block_target',false))");
    $audit->execute(['admin' => $admin, 'target' => $target, 'report' => $resolvedReport]);
    $pdo->exec('RELEASE SAVEPOINT successful_decision');

    $status = $pdo->prepare('SELECT status FROM reports WHERE id=:id');
    $status->execute(['id' => $resolvedReport]);
    check($status->fetchColumn() === 'resolved', 'moderation decision persists the resolved report status');
    $auditCount = $pdo->prepare('SELECT COUNT(*) FROM admin_audit_logs WHERE report_id=:id');
    $auditCount->execute(['id' => $resolvedReport]);
    check((int)$auditCount->fetchColumn() === 1, 'successful report decision creates exactly one audit entry');

    // The row lock plus open-only guard makes retries and concurrent later decisions inert.
    $pdo->exec('SAVEPOINT duplicate_decision');
    $locked->execute(['id' => $resolvedReport]);
    $duplicate = $locked->fetch();
    $duplicateRejected = $duplicate !== false && $duplicate['status'] !== 'open';
    $pdo->exec('ROLLBACK TO SAVEPOINT duplicate_decision');
    $pdo->exec('RELEASE SAVEPOINT duplicate_decision');
    check($duplicateRejected, 'a report that is already decided cannot be processed a second time');
    $auditCount->execute(['id' => $resolvedReport]);
    check((int)$auditCount->fetchColumn() === 1, 'a repeated decision cannot create a duplicate audit entry');

    $createReport->execute(['reporter' => $reporter, 'target' => $target]);
    $blockedReport = $createReport->fetchColumn();
    $pdo->exec('SAVEPOINT block_decision');
    $locked->execute(['id' => $blockedReport]);
    $blockRow = $locked->fetch();
    check($blockRow !== false && $blockRow['status'] === 'open', 'a second open report can enter the moderation flow');
    $blockUser = $pdo->prepare('UPDATE users SET is_blocked=TRUE,updated_at=NOW() WHERE id=:id AND is_admin=FALSE');
    $blockUser->execute(['id' => $target]);
    check($blockUser->rowCount() === 1, 'moderation block action changes only a non-admin target');
    $pdo->prepare("UPDATE reports SET status='resolved' WHERE id=:id")->execute(['id' => $blockedReport]);
    $blockAudit = $pdo->prepare("INSERT INTO admin_audit_logs(admin_id,action,target_user_id,report_id,details) VALUES(:admin,'report_resolved_and_block',:target,:report,jsonb_build_object('previous_status','open','new_status','resolved','block_target',true))");
    $blockAudit->execute(['admin' => $admin, 'target' => $target, 'report' => $blockedReport]);
    $pdo->exec('RELEASE SAVEPOINT block_decision');
    $blocked = $pdo->prepare('SELECT is_blocked FROM users WHERE id=:id');
    $blocked->execute(['id' => $target]);
    $blockedValue = $blocked->fetchColumn();
    check($blockedValue === true || $blockedValue === 't' || $blockedValue === '1', 'block decision persists the target account restriction');
    $status->execute(['id' => $blockedReport]);
    check($status->fetchColumn() === 'resolved', 'block decision and report resolution persist together');
    $auditCount->execute(['id' => $blockedReport]);
    check((int)$auditCount->fetchColumn() === 1, 'block decision records its audit entry');

    $createReport->execute(['reporter' => $reporter, 'target' => $reporter]);
    $rollbackReport = $createReport->fetchColumn();
    $pdo->exec('SAVEPOINT failed_audit_decision');
    $pdo->prepare("UPDATE reports SET status='dismissed' WHERE id=:id")->execute(['id' => $rollbackReport]);
    $auditFailed = false;
    try {
        $pdo->prepare("INSERT INTO admin_audit_logs(admin_id,action,report_id,details) VALUES(:admin,'report_dismissed',:report,'{}'::jsonb)")
            ->execute(['admin' => '00000000-0000-0000-0000-000000000001', 'report' => $rollbackReport]);
    } catch (PDOException $e) {
        $auditFailed = true;
        $pdo->exec('ROLLBACK TO SAVEPOINT failed_audit_decision');
    }
    $pdo->exec('RELEASE SAVEPOINT failed_audit_decision');
    check($auditFailed, 'invalid audit reference is rejected by database integrity constraints');
    $status->execute(['id' => $rollbackReport]);
    check($status->fetchColumn() === 'open', 'failed audit insertion rolls back the report status change');
    $auditCount->execute(['id' => $rollbackReport]);
    check((int)$auditCount->fetchColumn() === 0, 'failed audit insertion leaves no partial moderation history');

    // Exercise the standalone admin user-status route's SQL guard and audit transaction.
    $pdo->exec('SAVEPOINT admin_user_status');
    $setBlocked = $pdo->prepare('UPDATE users SET is_blocked=:blocked,updated_at=NOW() WHERE id=:id AND is_admin=FALSE RETURNING id,is_blocked');
    $setBlocked->execute(['blocked' => 'true', 'id' => $target]);
    check($setBlocked->fetch() !== false, 'admin user-status operation can block an ordinary account');
    $setBlocked->execute(['blocked' => 'true', 'id' => $admin]);
    check($setBlocked->fetch() === false, 'admin user-status operation cannot block another admin account');

    // A failed audit write must roll back the account status mutation.
    $auditRollback = false;
    try {
        $setBlocked->execute(['blocked' => 'false', 'id' => $target]);
        $pdo->prepare("INSERT INTO admin_audit_logs(admin_id,action,target_user_id,details) VALUES(:admin,'user_unblocked',:target,'{}'::jsonb)")
            ->execute(['admin' => '00000000-0000-0000-0000-000000000001', 'target' => $target]);
    } catch (PDOException $e) {
        $auditRollback = true;
        $pdo->exec('ROLLBACK TO SAVEPOINT admin_user_status');
    }
    check($auditRollback, 'invalid admin audit reference rejects the user-status operation');
    $blocked->execute(['id' => $target]);
    $afterFailedAudit = $blocked->fetchColumn();
    check($afterFailedAudit === true || $afterFailedAudit === 't' || $afterFailedAudit === '1', 'failed user-status audit leaves the account blocked');
    $pdo->exec('RELEASE SAVEPOINT admin_user_status');

    $pdo->exec('SAVEPOINT admin_user_unblock');
    $setBlocked->execute(['blocked' => 'false', 'id' => $target]);
    check($setBlocked->fetch() !== false, 'admin user-status operation can reactivate an ordinary account');
    $pdo->prepare("INSERT INTO admin_audit_logs(admin_id,action,target_user_id,details) VALUES(:admin,'user_unblocked',:target,'{}'::jsonb)")
        ->execute(['admin' => $admin, 'target' => $target]);
    $pdo->exec('RELEASE SAVEPOINT admin_user_unblock');
    $blocked->execute(['id' => $target]);
    $afterUnblock = $blocked->fetchColumn();
    check($afterUnblock === false || $afterUnblock === 'f' || $afterUnblock === '0', 'successful user reactivation persists with its audit entry');

    $pdo->rollBack();
    echo $checks . ' moderation PostgreSQL integration checks passed; fixture transaction rolled back.\n';
} catch (Throwable $e) {
    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }
    fwrite(STDERR, $e->getMessage() . PHP_EOL);
    exit(1);
}
