<?php
declare(strict_types=1);

$dsn = getenv('GAPINO_TEST_DSN');
if (!$dsn) {
    fwrite(STDERR, "GAPINO_TEST_DSN is required.\n");
    exit(2);
}
$connect = static fn(): PDO => new PDO(
    $dsn,
    getenv('PGUSER') ?: 'postgres',
    getenv('PGPASSWORD') ?: 'postgres',
    [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC]
);
$a = $connect();
$b = $connect();
$schema = file_get_contents(__DIR__ . '/../database/schema.sql');
if ($schema === false) throw new RuntimeException('Unable to read database/schema.sql');
$a->exec($schema);

$checks = 0;
function check(bool $ok, string $message): void {
    global $checks;
    if (!$ok) throw new RuntimeException('[FAIL] ' . $message);
    $checks++;
    echo '[PASS] ' . $message . PHP_EOL;
}

$suffix = bin2hex(random_bytes(5));
$userIds = [];
$roomId = null;
try {
    $insertUser = $a->prepare('INSERT INTO users(phone,display_name) VALUES(:phone,:name) RETURNING id');
    foreach (['owner','admin','member'] as $role) {
        $insertUser->execute(['phone' => '+1883' . $suffix . count($userIds), 'name' => 'Role fixture ' . $role]);
        $userIds[$role] = (string)$insertUser->fetchColumn();
    }
    $roomId = (string)$a->query("INSERT INTO rooms(title,is_public) VALUES('Role concurrency fixture',FALSE) RETURNING id")->fetchColumn();
    $member = $a->prepare('INSERT INTO room_members(room_id,user_id,role) VALUES(:r,:u,:role)');
    foreach ($userIds as $role => $id) $member->execute(['r' => $roomId, 'u' => $id, 'role' => $role]);

    // Connection A models the first owner-authorized transfer and holds the actor lock.
    $a->beginTransaction();
    $q = $a->prepare('SELECT role FROM room_members WHERE room_id=:r AND user_id=:u FOR UPDATE');
    $q->execute(['r' => $roomId, 'u' => $userIds['owner']]);
    check($q->fetchColumn() === 'owner', 'first transfer begins with the current owner');

    // Connection B cannot make a competing decision using a stale owner role.
    $b->beginTransaction();
    $lockBlocked = false;
    try {
        $q = $b->prepare('SELECT role FROM room_members WHERE room_id=:r AND user_id=:u FOR UPDATE NOWAIT');
        $q->execute(['r' => $roomId, 'u' => $userIds['owner']]);
    } catch (PDOException $e) {
        $lockBlocked = $e->getCode() === '55P03';
    }
    $b->rollBack();
    check($lockBlocked, 'a concurrent ownership change cannot pass the current-owner row lock');

    // Complete the first transfer atomically, then ensure the former owner cannot transfer again.
    $a->prepare("UPDATE room_members SET role='admin' WHERE room_id=:r AND user_id=:u")
        ->execute(['r' => $roomId, 'u' => $userIds['owner']]);
    $a->prepare("UPDATE room_members SET role='owner' WHERE room_id=:r AND user_id=:u")
        ->execute(['r' => $roomId, 'u' => $userIds['admin']]);
    $a->commit();

    $b->beginTransaction();
    $q = $b->prepare('SELECT role FROM room_members WHERE room_id=:r AND user_id=:u FOR UPDATE');
    $q->execute(['r' => $roomId, 'u' => $userIds['owner']]);
    $formerOwnerRole = $q->fetchColumn();
    $b->rollBack();
    check($formerOwnerRole === 'admin', 'the former owner observes the committed role change before a second transfer');

    $q = $a->prepare("SELECT COUNT(*) FROM room_members WHERE room_id=:r AND role='owner'");
    $q->execute(['r' => $roomId]);
    check((int)$q->fetchColumn() === 1, 'ownership transfer leaves exactly one owner');

    $q = $a->prepare('SELECT role FROM room_members WHERE room_id=:r AND user_id=:u');
    $q->execute(['r' => $roomId, 'u' => $userIds['admin']]);
    check($q->fetchColumn() === 'owner', 'the selected existing member becomes the owner');

    // A concurrent leave must serialize against promotion of that same member to owner.
    $a->beginTransaction();
    $q = $a->prepare('SELECT role FROM room_members WHERE room_id=:r AND user_id=:u FOR UPDATE');
    $q->execute(['r' => $roomId, 'u' => $userIds['admin']]);
    check($q->fetchColumn() === 'owner', 'second transfer starts from the new owner');
    $q = $a->prepare('SELECT role FROM room_members WHERE room_id=:r AND user_id=:u FOR UPDATE');
    $q->execute(['r' => $roomId, 'u' => $userIds['member']]);
    check($q->fetchColumn() === 'member', 'the transfer target is still an ordinary member');

    $b->beginTransaction();
    $leaveBlocked = false;
    try {
        $q = $b->prepare('SELECT role FROM room_members WHERE room_id=:r AND user_id=:u FOR UPDATE NOWAIT');
        $q->execute(['r' => $roomId, 'u' => $userIds['member']]);
    } catch (PDOException $e) {
        $leaveBlocked = $e->getCode() === '55P03';
    }
    $b->rollBack();
    check($leaveBlocked, 'a concurrent leave waits for the transfer target membership lock');

    $a->prepare("UPDATE room_members SET role='admin' WHERE room_id=:r AND user_id=:u")
        ->execute(['r' => $roomId, 'u' => $userIds['admin']]);
    $a->prepare("UPDATE room_members SET role='owner' WHERE room_id=:r AND user_id=:u")
        ->execute(['r' => $roomId, 'u' => $userIds['member']]);
    $a->commit();

    $b->beginTransaction();
    $q = $b->prepare('SELECT role FROM room_members WHERE room_id=:r AND user_id=:u FOR UPDATE');
    $q->execute(['r' => $roomId, 'u' => $userIds['member']]);
    $leaveRole = $q->fetchColumn();
    $b->rollBack();
    check($leaveRole === 'owner', 'leave observes the committed owner role and must reject departure');

    $q = $a->prepare("SELECT COUNT(*) FROM room_members WHERE room_id=:r AND role='owner'");
    $q->execute(['r' => $roomId]);
    check((int)$q->fetchColumn() === 1, 'concurrent transfer and leave preserve exactly one owner');

    echo $checks . ' group role concurrency integration checks passed.' . PHP_EOL;
} catch (Throwable $e) {
    foreach ([$a, $b] as $db) if ($db->inTransaction()) $db->rollBack();
    fwrite(STDERR, $e->getMessage() . PHP_EOL);
    exit(1);
} finally {
    if ($roomId !== null) $a->prepare('DELETE FROM rooms WHERE id=:r')->execute(['r' => $roomId]);
    foreach ($userIds as $id) $a->prepare('DELETE FROM users WHERE id=:u')->execute(['u' => $id]);
}
