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
$root = dirname(__DIR__);
$schema = file_get_contents($root . '/database/schema.sql');
$migration = file_get_contents($root . '/database/migrations/006_admin_moderation_audit.sql');
if ($schema === false || $migration === false) {
    throw new RuntimeException('Marketplace schema or audit migration is unavailable.');
}
$pdo->exec($schema);
$pdo->exec($migration);

$checks = 0;
function checkHttp(bool $condition, string $message): void {
    global $checks;
    if (!$condition) {
        throw new RuntimeException('[FAIL] ' . $message);
    }
    $checks++;
    echo '[PASS] ' . $message . PHP_EOL;
}
function base64Url(string $value): string {
    return rtrim(strtr(base64_encode($value), '+/', '-_'), '=');
}
function makeToken(string $userId, string $secret): string {
    $header = base64Url(json_encode(['typ'=>'JWT','alg'=>'HS256'], JSON_THROW_ON_ERROR));
    $payload = base64Url(json_encode(['sub'=>$userId,'iat'=>time(),'exp'=>time()+300], JSON_THROW_ON_ERROR));
    $signature = base64Url(hash_hmac('sha256', $header . '.' . $payload, $secret, true));
    return $header . '.' . $payload . '.' . $signature;
}
function requestJson(string $base, string $method, string $path, ?string $token = null, ?array $body = null): array {
    $headers = ['Content-Type: application/json'];
    if ($token !== null) $headers[] = 'Authorization: Bearer ' . $token;
    $options = [
        'http' => [
            'method' => $method,
            'header' => implode("\r\n", $headers),
            'content' => $body === null ? '' : json_encode($body, JSON_UNESCAPED_UNICODE | JSON_THROW_ON_ERROR),
            'ignore_errors' => true,
            'timeout' => 4,
        ],
    ];
    $context = stream_context_create($options);
    $raw = @file_get_contents($base . $path, false, $context);
    $status = 0;
    foreach (($http_response_header ?? []) as $header) {
        if (preg_match('#^HTTP/\S+\s+(\d{3})#', $header, $match)) $status = (int)$match[1];
    }
    $decoded = is_string($raw) ? json_decode($raw, true) : null;
    return ['status'=>$status, 'body'=>is_array($decoded) ? $decoded : [], 'raw'=>$raw];
}

$suffix = bin2hex(random_bytes(6));
$ownerId = null;
$adminId = null;
$adId = null;
$serviceId = null;
$server = null;
$portSocket = stream_socket_server('tcp://127.0.0.1:0', $errno, $errstr);
if ($portSocket === false) throw new RuntimeException('Unable to reserve local HTTP test port: ' . $errstr);
$address = stream_socket_get_name($portSocket, false);
$port = (int)substr(strrchr((string)$address, ':'), 1);
fclose($portSocket);

$secret = 'gapino-http-marketplace-test-secret-2026';
$environment = getenv();
if (!is_array($environment)) $environment = [];
$environment = array_merge($environment, [
    'APP_ENV'=>'local',
    'JWT_SECRET'=>$secret,
    'DB_HOST'=>'127.0.0.1',
    'DB_PORT'=>'5432',
    'DB_NAME'=>'gapino_test',
    'DB_USER'=>getenv('PGUSER') ?: 'postgres',
    'DB_PASSWORD'=>getenv('PGPASSWORD') ?: 'postgres',
]);
$descriptors = [
    0 => ['pipe', 'r'],
    1 => ['file', '/dev/null', 'a'],
    2 => ['file', '/dev/null', 'a'],
];

try {
    $user = $pdo->prepare('INSERT INTO users(phone,display_name) VALUES(:phone,:name) RETURNING id');
    $user->execute(['phone'=>'+1771'.$suffix,'name'=>'HTTP Marketplace Owner']);
    $ownerId = (string)$user->fetchColumn();
    $user->execute(['phone'=>'+1772'.$suffix,'name'=>'HTTP Marketplace Admin']);
    $adminId = (string)$user->fetchColumn();
    $pdo->prepare('UPDATE users SET is_admin=TRUE WHERE id=:id')->execute(['id'=>$adminId]);
    $pdo->prepare("UPDATE revenue_settings SET setting_value='{\"12\":1200,\"24\":2200,\"36\":3200}'::jsonb WHERE setting_key='ad_prices'")->execute();

    $ownerToken = makeToken($ownerId, $secret);
    $adminToken = makeToken($adminId, $secret);
    $server = proc_open([PHP_BINARY, '-d', 'variables_order=EGPCS', '-S', '127.0.0.1:' . $port, '-t', $root . '/public', $root . '/public/index.php'], $descriptors, $pipes, $root, $environment);
    if (!is_resource($server)) throw new RuntimeException('Unable to start PHP HTTP test server.');
    fclose($pipes[0]);
    $base = 'http://127.0.0.1:' . $port;
    $healthy = false;
    for ($attempt=0; $attempt<40; $attempt++) {
        $health = @file_get_contents($base . '/health');
        if (is_string($health) && str_contains($health, '"ok":true')) { $healthy = true; break; }
        usleep(100000);
    }
    checkHttp($healthy, 'PHP built-in HTTP server starts and responds to health check');

    $created = requestJson($base, 'POST', '/v1/ads', $ownerToken, [
        'title'=>'HTTP test advertisement',
        'description'=>'Temporary end-to-end fixture',
        'image_url'=>'https://example.test/http-marketplace.png',
        'duration_hours'=>12,
    ]);
    checkHttp($created['status']===201, 'authenticated owner creates an advertisement through HTTP (HTTP ' . $created['status'] . '): ' . substr((string)($created['raw'] ?? ''), 0, 1000));
    $ad = $created['body']['advertisement'] ?? [];
    $adId = (string)($ad['id'] ?? '');
    checkHttp($adId!=='' && ($ad['status']??'')==='pending_payment' && (int)($ad['price']??0)===1200,
        'advertisement response uses pending-payment state and server-configured tariff');

    $order = $pdo->prepare("SELECT status,amount FROM revenue_orders WHERE item_type='advertisement' AND item_id=:id");
    $order->execute(['id'=>$adId]);
    $orderRow = $order->fetch();
    checkHttp(is_array($orderRow) && $orderRow['status']==='pending' && (int)$orderRow['amount']===1200,
        'advertisement and pending revenue order persist together');

    $publicAds = requestJson($base, 'GET', '/v1/ads', $ownerToken);
    $visibleIds = array_column($publicAds['body']['ads'] ?? [], 'id');
    checkHttp(!in_array($adId, $visibleIds, true), 'unpaid advertisement is not visible in public HTTP listing');

    $manualPaid = requestJson($base, 'POST', '/v1/admin/revenue/ads/' . $adId . '/status', $adminToken, ['status'=>'paid']);
    checkHttp($manualPaid['status']===403, 'admin cannot manually mark an advertisement order paid');
    $order->execute(['id'=>$adId]);
    $orderRow = $order->fetch();
    checkHttp($orderRow['status']==='pending', 'rejected manual payment confirmation leaves revenue order pending');

    $activateUnpaid = requestJson($base, 'POST', '/v1/admin/revenue/ads/' . $adId . '/status', $adminToken, ['status'=>'active']);
    checkHttp($activateUnpaid['status']===409, 'admin cannot publish an advertisement without a paid order');
    $publicAds = requestJson($base, 'GET', '/v1/ads', $ownerToken);
    $visibleIds = array_column($publicAds['body']['ads'] ?? [], 'id');
    checkHttp(!in_array($adId, $visibleIds, true), 'blocked unpaid advertisement remains absent from public HTTP listing');

    $invalidImage = requestJson($base, 'POST', '/v1/ads', $ownerToken, [
        'title'=>'Invalid image fixture',
        'description'=>'HTTP validation fixture',
        'image_url'=>'http://example.test/insecure.png',
        'duration_hours'=>12,
    ]);
    checkHttp($invalidImage['status']===422, 'advertisement endpoint rejects non-HTTPS image URLs');

    $nonAdminAccess = requestJson($base, 'GET', '/v1/admin/revenue', $ownerToken);
    checkHttp($nonAdminAccess['status']===403, 'non-admin account cannot read revenue administration over HTTP');

    $service = requestJson($base, 'POST', '/v1/services', $ownerToken, [
        'title'=>'HTTP test service',
        'category'=>'testing',
        'description'=>'Temporary service listing fixture',
        'contact'=>'test@example.test',
        'price_label'=>'negotiable',
    ]);
    checkHttp($service['status']===201, 'authenticated owner creates a service listing through HTTP');
    $serviceId = (string)($service['body']['service']['id'] ?? '');
    checkHttp($serviceId!=='' && ($service['body']['service']['status']??'')==='pending_review',
        'new service listing enters administrator review queue');

    $approveService = requestJson($base, 'POST', '/v1/admin/revenue/services/' . $serviceId . '/status', $adminToken, ['status'=>'active']);
    checkHttp($approveService['status']===200, 'administrator approves service listing through HTTP');
    $publicServices = requestJson($base, 'GET', '/v1/services', $ownerToken);
    $serviceIds = array_column($publicServices['body']['services'] ?? [], 'id');
    checkHttp(in_array($serviceId, $serviceIds, true), 'approved service listing appears in public HTTP discovery');

    echo $checks . ' marketplace HTTP end-to-end checks passed.' . PHP_EOL;
} catch (Throwable $e) {
    fwrite(STDERR, $e->getMessage() . PHP_EOL);
    exit(1);
} finally {
    if (is_resource($server)) {
        proc_terminate($server);
        proc_close($server);
    }
    if ($adId !== null && $adId !== '') {
        $pdo->prepare("DELETE FROM admin_audit_logs WHERE details->>'item_id'=:id")->execute(['id'=>$adId]);
        $pdo->prepare("DELETE FROM revenue_orders WHERE item_id=:id AND item_type='advertisement'")->execute(['id'=>$adId]);
        $pdo->prepare('DELETE FROM advertisements WHERE id=:id')->execute(['id'=>$adId]);
    }
    if ($serviceId !== null && $serviceId !== '') {
        $pdo->prepare("DELETE FROM admin_audit_logs WHERE details->>'item_id'=:id")->execute(['id'=>$serviceId]);
        $pdo->prepare('DELETE FROM service_listings WHERE id=:id')->execute(['id'=>$serviceId]);
    }
    if ($adminId !== null) $pdo->prepare('DELETE FROM admin_audit_logs WHERE admin_id=:id')->execute(['id'=>$adminId]);
    if ($ownerId !== null) $pdo->prepare('DELETE FROM users WHERE id=:id')->execute(['id'=>$ownerId]);
    if ($adminId !== null) $pdo->prepare('DELETE FROM users WHERE id=:id')->execute(['id'=>$adminId]);
}
