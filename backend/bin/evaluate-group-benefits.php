<?php
declare(strict_types=1);

// Run from cron every five minutes. This records benefit qualification transitions;
// it does not collect fees or grant a monetary exemption.
$base = dirname(__DIR__);
require $base . '/vendor/autoload.php';

use Dotenv\Dotenv;

if (file_exists($base . '/.env')) {
    Dotenv::createImmutable($base)->safeLoad();
}

$dsn = sprintf(
    'pgsql:host=%s;port=%s;dbname=%s',
    $_ENV['DB_HOST'] ?? '127.0.0.1',
    $_ENV['DB_PORT'] ?? '5432',
    $_ENV['DB_NAME'] ?? 'gapino'
);
$pdo = new PDO(
    $dsn,
    $_ENV['DB_USER'] ?? 'gapino',
    $_ENV['DB_PASSWORD'] ?? '',
    [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
    ]
);

$lock = $pdo->query("SELECT pg_try_advisory_lock(hashtext('gapino_group_benefit_evaluator'))")->fetchColumn();
if (!in_array(strtolower((string)$lock), ['1', 't', 'true'], true)) {
    fwrite(STDOUT, "Another evaluator is already running; exiting.\n");
    exit(0);
}

$groups = $pdo->query("
    SELECT
        r.id AS room_id,
        EXISTS (
            SELECT 1
            FROM subscriptions s
            WHERE s.user_id = owner.user_id
              AND LOWER(s.plan) LIKE 'gold%'
              AND s.status = 'active'
              AND (s.starts_at IS NULL OR s.starts_at <= NOW())
              AND (s.ends_at IS NULL OR s.ends_at >= NOW())
        ) AS owner_is_gold,
        (
            SELECT COUNT(*)::int
            FROM room_members member
            WHERE member.room_id = r.id
              AND EXISTS (
                  SELECT 1
                  FROM messages msg
                  WHERE msg.room_id = r.id
                    AND msg.sender_id = member.user_id
                    AND msg.created_at >= NOW() - INTERVAL '30 days'
              )
        ) AS active_member_count
    FROM rooms r
    JOIN room_members owner
      ON owner.room_id = r.id AND owner.role = 'owner'
    WHERE r.is_public = FALSE
")->fetchAll();

$qualifiedCount = 0;
$graceStartedCount = 0;
$pdo->beginTransaction();
try {
    $qualified = $pdo->prepare("
        INSERT INTO group_benefit_state(room_id, last_qualified_at, grace_until, updated_at)
        VALUES(:room, NOW(), NULL, NOW())
        ON CONFLICT(room_id) DO UPDATE
        SET last_qualified_at = NOW(), grace_until = NULL, updated_at = NOW()
    ");
    $notQualified = $pdo->prepare("
        INSERT INTO group_benefit_state(room_id, updated_at)
        VALUES(:room, NOW())
        ON CONFLICT(room_id) DO UPDATE
        SET grace_until = CASE
            WHEN group_benefit_state.last_qualified_at IS NOT NULL
             AND group_benefit_state.grace_until IS NULL
            THEN NOW() + INTERVAL '14 days'
            ELSE group_benefit_state.grace_until
        END,
        updated_at = NOW()
    ");

    foreach ($groups as $group) {
        $isGold = in_array(strtolower((string)$group['owner_is_gold']), ['1', 't', 'true'], true);
        $isQualified = $isGold && (int)$group['active_member_count'] >= 100;
        if ($isQualified) {
            $qualified->execute(['room' => $group['room_id']]);
            $qualifiedCount++;
        } else {
            $notQualified->execute(['room' => $group['room_id']]);
        }
    }

    $graceStartedCount = (int)$pdo->query("
        SELECT COUNT(*)
        FROM group_benefit_state
        WHERE grace_until >= NOW() - INTERVAL '6 minutes'
          AND grace_until <= NOW() + INTERVAL '14 days'
    ")->fetchColumn();
    $pdo->commit();
} catch (Throwable $e) {
    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }
    throw $e;
}

fwrite(STDOUT, json_encode([
    'groups_processed' => count($groups),
    'currently_qualified' => $qualifiedCount,
    'grace_windows_started_or_recent' => $graceStartedCount,
    'checked_at_utc' => gmdate(DATE_ATOM),
], JSON_UNESCAPED_SLASHES) . PHP_EOL);
