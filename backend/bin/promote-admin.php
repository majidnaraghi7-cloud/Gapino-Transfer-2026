<?php
declare(strict_types=1);

// Run only from the server shell after the owner has registered with phone OTP.
// Set ADMIN_PHONE in backend/.env, then run: php bin/promote-admin.php
if (PHP_SAPI !== 'cli') { http_response_code(404); exit(1); }
$base = dirname(__DIR__);
require $base . '/vendor/autoload.php';
if (is_file($base . '/.env')) Dotenv\Dotenv::createImmutable($base)->safeLoad();
$phone = trim((string)($_ENV['ADMIN_PHONE'] ?? ''));
if (!preg_match('/^\\+?[0-9]{10,15}$/', $phone)) {
    fwrite(STDERR, "Set a valid ADMIN_PHONE in backend/.env first.\n");
    exit(2);
}
$dsn = sprintf('pgsql:host=%s;port=%s;dbname=%s', $_ENV['DB_HOST'] ?? '127.0.0.1', $_ENV['DB_PORT'] ?? '5432', $_ENV['DB_NAME'] ?? 'gapino');
$pdo = new PDO($dsn, $_ENV['DB_USER'] ?? 'gapino', $_ENV['DB_PASSWORD'] ?? '', [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
$stmt = $pdo->prepare('UPDATE users SET is_admin=TRUE, updated_at=NOW() WHERE phone=:phone RETURNING id, phone');
$stmt->execute(['phone' => $phone]);
$user = $stmt->fetch(PDO::FETCH_ASSOC);
if (!$user) {
    fwrite(STDERR, "No registered account found for ADMIN_PHONE. Register that phone in the app first, then rerun.\n");
    exit(3);
}
fwrite(STDOUT, "Admin role granted to registered account {$user['phone']} ({$user['id']}). Remove ADMIN_PHONE from .env after this one-time operation.\n");
