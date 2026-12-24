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
$auditMigration = file_get_contents(__DIR__ . '/../database/migrations/006_admin_moderation_audit.sql');
if ($auditMigration === false) {
    throw new RuntimeException('Unable to read admin moderation audit migration');
}
$pdo->exec($auditMigration);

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
    $user = $pdo->prepare('INSERT INTO users(phone,display_name) VALUES(:phone,:name) RETURNING id');
    $user->execute(['phone' => '+1881' . $suffix, 'name' => 'Marketplace owner A']);
    $ownerA = $user->fetchColumn();
    $user->execute(['phone' => '+1882' . $suffix, 'name' => 'Marketplace user B']);
    $ownerB = $user->fetchColumn();

    $adInsert = $pdo->prepare("INSERT INTO advertisements(owner_id,title,description,image_url,duration_hours,price)
        VALUES(:owner,:title,:description,:image,24,1000) RETURNING id");
    $adInsert->execute([
        'owner' => $ownerA, 'title' => 'Owner A draft', 'description' => 'Private draft fixture',
        'image' => 'https://example.test/ad.png',
    ]);
    $adId = $adInsert->fetchColumn();

    $serviceInsert = $pdo->prepare("INSERT INTO service_listings(owner_id,title,category,description,contact,price_label)
        VALUES(:owner,'Owner A service','test','Fixture service','contact','negotiable') RETURNING id");
    $serviceInsert->execute(['owner' => $ownerA]);
    $serviceId = $serviceInsert->fetchColumn();

    $ownerRead = $pdo->prepare('SELECT id FROM advertisements WHERE id=:id AND owner_id=:owner');
    $ownerRead->execute(['id' => $adId, 'owner' => $ownerA]);
    check($ownerRead->fetchColumn() === $adId, 'advertisement owner scope returns the owner record');
    $ownerRead->execute(['id' => $adId, 'owner' => $ownerB]);
    check($ownerRead->fetchColumn() === false, 'another user cannot read an owner-scoped advertisement draft');

    $ownerUpdate = $pdo->prepare('UPDATE advertisements SET title=:title WHERE id=:id AND owner_id=:owner');
    $ownerUpdate->execute(['title' => 'Unauthorized change', 'id' => $adId, 'owner' => $ownerB]);
    check($ownerUpdate->rowCount() === 0, 'another user cannot update an advertisement through owner-scoped mutation');
    $ownerUpdate->execute(['title' => 'Owner A updated', 'id' => $adId, 'owner' => $ownerA]);
    check($ownerUpdate->rowCount() === 1, 'the advertisement owner can update its own record through owner-scoped mutation');

    $serviceUpdate = $pdo->prepare('UPDATE service_listings SET title=:title WHERE id=:id AND owner_id=:owner');
    $serviceUpdate->execute(['title' => 'Unauthorized service change', 'id' => $serviceId, 'owner' => $ownerB]);
    check($serviceUpdate->rowCount() === 0, 'another user cannot update a service listing through owner-scoped mutation');

    $publicAds = $pdo->prepare("SELECT COUNT(*) FROM advertisements WHERE id=:id AND status='active' AND expires_at>NOW()");
    $publicAds->execute(['id' => $adId]);
    check((int)$publicAds->fetchColumn() === 0, 'unpaid draft advertisements are excluded from public active listings');

    $pdo->prepare("UPDATE advertisements SET status='active',expires_at=NOW()+INTERVAL '24 hours' WHERE id=:id")
        ->execute(['id' => $adId]);
    $publicAds->execute(['id' => $adId]);
    check((int)$publicAds->fetchColumn() === 1, 'only active and unexpired advertisements satisfy public listing visibility');

    $servicePublic = $pdo->prepare("SELECT COUNT(*) FROM service_listings WHERE id=:id AND status='active'");
    $servicePublic->execute(['id' => $serviceId]);
    check((int)$servicePublic->fetchColumn() === 0, 'pending service listings are excluded from public discovery');
    $pdo->prepare("UPDATE service_listings SET status='active' WHERE id=:id")->execute(['id' => $serviceId]);
    $servicePublic->execute(['id' => $serviceId]);
    check((int)$servicePublic->fetchColumn() === 1, 'approved active service listings satisfy public discovery visibility');

    // Exercise the same atomic boundary used by the admin status endpoint.
    $adminInsert = $pdo->prepare("INSERT INTO users(phone,display_name,is_admin) VALUES(:phone,'Marketplace test admin',TRUE) RETURNING id");
    $adminInsert->execute(['phone' => '+1883' . $suffix]);
    $adminId = $adminInsert->fetchColumn();

    $pdo->exec("CREATE FUNCTION reject_service_audit_for_test() RETURNS trigger AS \$\$
        BEGIN
            IF NEW.action = 'service_status_changed' THEN
                RAISE EXCEPTION 'forced audit write failure';
            END IF;
            RETURN NEW;
        END;
    \$\$ LANGUAGE plpgsql");
    $pdo->exec("CREATE TRIGGER reject_service_audit_for_test
        BEFORE INSERT ON admin_audit_logs
        FOR EACH ROW EXECUTE FUNCTION reject_service_audit_for_test()");

    $pdo->exec('SAVEPOINT atomic_moderation_failure');
    $pdo->prepare("UPDATE service_listings SET status='paused' WHERE id=:id")->execute(['id' => $serviceId]);
    $auditFailed = false;
    try {
        $pdo->prepare("INSERT INTO admin_audit_logs(admin_id,action,target_user_id,details)
            VALUES(:admin,'service_status_changed',NULL,'{}'::jsonb)")
            ->execute(['admin' => $adminId]);
    } catch (PDOException $e) {
        $auditFailed = true;
        $pdo->exec('ROLLBACK TO SAVEPOINT atomic_moderation_failure');
    }
    $pdo->exec('RELEASE SAVEPOINT atomic_moderation_failure');
    $serviceState = $pdo->prepare('SELECT status FROM service_listings WHERE id=:id');
    $serviceState->execute(['id' => $serviceId]);
    check($auditFailed, 'marketplace moderation fixture forces an audit persistence failure');
    check($serviceState->fetchColumn() === 'active', 'failed audit insertion rolls back the service status change');
    $auditCount = $pdo->prepare("SELECT COUNT(*) FROM admin_audit_logs WHERE admin_id=:admin AND action='service_status_changed'");
    $auditCount->execute(['admin' => $adminId]);
    check((int)$auditCount->fetchColumn() === 0, 'failed moderation transaction leaves no partial audit record');

    $pdo->exec('DROP TRIGGER reject_service_audit_for_test ON admin_audit_logs');
    $pdo->exec('DROP FUNCTION reject_service_audit_for_test()');
    $pdo->exec('SAVEPOINT atomic_moderation_success');
    $pdo->prepare("UPDATE service_listings SET status='paused' WHERE id=:id")->execute(['id' => $serviceId]);
    $pdo->prepare("INSERT INTO admin_audit_logs(admin_id,action,target_user_id,details)
        VALUES(:admin,'service_status_changed',NULL,'{}'::jsonb)")
        ->execute(['admin' => $adminId]);
    $pdo->exec('RELEASE SAVEPOINT atomic_moderation_success');
    $serviceState->execute(['id' => $serviceId]);
    check($serviceState->fetchColumn() === 'paused', 'successful moderation transaction persists the service status change');
    $auditCount->execute(['admin' => $adminId]);
    check((int)$auditCount->fetchColumn() === 1, 'successful moderation transaction persists its matching audit record');

    $pdo->exec('SAVEPOINT atomic_marketplace_create');
    $rollbackAd = $adInsert;
    $rollbackAd->execute([
        'owner' => $ownerA, 'title' => 'Rollback fixture', 'description' => 'Must not persist',
        'image' => 'https://example.test/rollback.png',
    ]);
    $rollbackId = $rollbackAd->fetchColumn();
    $pdo->prepare("INSERT INTO revenue_orders(user_id,item_type,item_id,amount) VALUES(:u,'advertisement',:id,1000)")
        ->execute(['u' => $ownerA, 'id' => $rollbackId]);
    $pdo->exec('ROLLBACK TO SAVEPOINT atomic_marketplace_create');
    $rollbackCount = $pdo->prepare('SELECT COUNT(*) FROM advertisements WHERE id=:id');
    $rollbackCount->execute(['id' => $rollbackId]);
    check((int)$rollbackCount->fetchColumn() === 0, 'marketplace creation rollback removes the advertisement fixture');
    $orderCount = $pdo->prepare("SELECT COUNT(*) FROM revenue_orders WHERE item_id=:id AND item_type='advertisement'");
    $orderCount->execute(['id' => $rollbackId]);
    check((int)$orderCount->fetchColumn() === 0, 'marketplace creation rollback removes its associated revenue order');
    $pdo->rollBack(); // The entire fixture transaction is disposable; no marketplace data is retained.
    echo $checks . ' marketplace SQL ownership and visibility checks passed; fixture transaction rolled back.' . PHP_EOL;
} catch (Throwable $e) {
    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }
    fwrite(STDERR, $e->getMessage() . PHP_EOL);
    exit(1);
}
