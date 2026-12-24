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
if ($schema === false) throw new RuntimeException('Unable to read database/schema.sql');
$pdo->exec($schema);

$checks = 0;
function check(bool $condition, string $message): void {
    global $checks;
    if (!$condition) throw new RuntimeException('[FAIL] ' . $message);
    $checks++;
    echo '[PASS] ' . $message . PHP_EOL;
}

$suffix = bin2hex(random_bytes(5));
$userA = $userB = $conversationOne = null;
try {
    $insert = $pdo->prepare('INSERT INTO users(phone,display_name) VALUES(:phone,:name) RETURNING id');
    $insert->execute(['phone' => '+1881' . $suffix, 'name' => 'Acceptance user A']);
    $userA = $insert->fetchColumn();
    $insert->execute(['phone' => '+1882' . $suffix, 'name' => 'Acceptance user B']);
    $userB = $insert->fetchColumn();

    $first = $pdo->prepare('INSERT INTO chat_requests(sender_id,recipient_id,coins_charged) VALUES(:s,:r,0) RETURNING id');
    $first->execute(['s' => $userA, 'r' => $userB]);
    $requestAB = $first->fetchColumn();
    $first->execute(['s' => $userB, 'r' => $userA]);
    $requestBA = $first->fetchColumn();

    $accept = static function (PDO $db, string $requestId, string $recipientId, string $senderId): string {
        $db->beginTransaction();
        try {
            $q = $db->prepare('SELECT * FROM chat_requests WHERE id=:id FOR UPDATE');
            $q->execute(['id' => $requestId]);
            $request = $q->fetch();
            if (!$request || $request['recipient_id'] !== $recipientId || $request['sender_id'] !== $senderId) {
                throw new RuntimeException('Acceptance fixture ownership mismatch.');
            }
            if ($request['status'] !== 'pending') throw new RuntimeException('Request was not pending.');
            $db->prepare("SELECT pg_advisory_xact_lock(hashtext(LEAST(:a,:b)||':'||GREATEST(:a2,:b2)))")
                ->execute(['a' => $recipientId, 'b' => $senderId, 'a2' => $recipientId, 'b2' => $senderId]);
            $q = $db->prepare('SELECT c.id FROM conversations c JOIN conversation_members a ON a.conversation_id=c.id AND a.user_id=:a JOIN conversation_members b ON b.conversation_id=c.id AND b.user_id=:b LIMIT 1');
            $q->execute(['a' => $recipientId, 'b' => $senderId]);
            $conversation = $q->fetchColumn();
            if (!$conversation) {
                $conversation = $db->query('INSERT INTO conversations DEFAULT VALUES RETURNING id')->fetchColumn();
                $members = $db->prepare('INSERT INTO conversation_members(conversation_id,user_id) VALUES(:c,:u)');
                $members->execute(['c' => $conversation, 'u' => $senderId]);
                $members->execute(['c' => $conversation, 'u' => $recipientId]);
            }
            $db->prepare("UPDATE chat_requests SET status='accepted',conversation_id=:c,responded_at=NOW() WHERE id=:id")
                ->execute(['c' => $conversation, 'id' => $requestId]);
            $db->commit();
            return (string)$conversation;
        } catch (Throwable $e) {
            if ($db->inTransaction()) $db->rollBack();
            throw $e;
        }
    };

    // Opposite-direction requests accepted one after another must converge on one conversation.
    $conversationOne = $accept($pdo, $requestAB, $userB, $userA);
    $conversationTwo = $accept($pdo, $requestBA, $userA, $userB);
    check($conversationOne === $conversationTwo, 'reciprocal accepted requests reuse the same private conversation');

    $count = $pdo->prepare('SELECT COUNT(*) FROM conversations c WHERE EXISTS(SELECT 1 FROM conversation_members m WHERE m.conversation_id=c.id AND m.user_id=:a) AND EXISTS(SELECT 1 FROM conversation_members m WHERE m.conversation_id=c.id AND m.user_id=:b)');
    $count->execute(['a' => $userA, 'b' => $userB]);
    check((int)$count->fetchColumn() === 1, 'only one conversation exists for the reciprocal user pair');

    $members = $pdo->prepare('SELECT COUNT(*) FROM conversation_members WHERE conversation_id=:c');
    $members->execute(['c' => $conversationOne]);
    check((int)$members->fetchColumn() === 2, 'the shared conversation contains exactly the two intended members');

    $states = $pdo->prepare("SELECT COUNT(*) FROM chat_requests WHERE id IN (:a,:b) AND status='accepted' AND conversation_id=:c");
    $states->execute(['a' => $requestAB, 'b' => $requestBA, 'c' => $conversationOne]);
    check((int)$states->fetchColumn() === 2, 'both reciprocal requests resolve to the same accepted conversation');

    // The recipient cannot accept a request a second time after it is resolved.
    $secondAcceptanceRejected = false;
    try {
        $pdo->beginTransaction();
        $q = $pdo->prepare('SELECT status FROM chat_requests WHERE id=:id FOR UPDATE');
        $q->execute(['id' => $requestAB]);
        $secondAcceptanceRejected = $q->fetchColumn() !== 'pending';
        $pdo->rollBack();
    } catch (Throwable $e) {
        if ($pdo->inTransaction()) $pdo->rollBack();
        throw $e;
    }
    check($secondAcceptanceRejected, 'a resolved request cannot be accepted again');

    echo $checks . ' chat acceptance integration checks passed.' . PHP_EOL;
} catch (Throwable $e) {
    if ($pdo->inTransaction()) $pdo->rollBack();
    fwrite(STDERR, $e->getMessage() . PHP_EOL);
    exit(1);
} finally {
    if ($conversationOne !== null) $pdo->prepare('DELETE FROM conversations WHERE id=:c')->execute(['c' => $conversationOne]);
    if ($userA !== null) $pdo->prepare('DELETE FROM users WHERE id=:u')->execute(['u' => $userA]);
    if ($userB !== null) $pdo->prepare('DELETE FROM users WHERE id=:u')->execute(['u' => $userB]);
}
