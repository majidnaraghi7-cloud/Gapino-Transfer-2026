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
