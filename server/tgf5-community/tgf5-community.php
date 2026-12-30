<?php
/**
 * Plugin Name: TGF5 Community
 * Description: Self-reported TGF5 scores and explicitly shared tweak IDs.
 * Version: 1.1.1
 * Requires PHP: 8.1
 */
if (!defined('ABSPATH')) { exit; }

function tgf5_table(): string { global $wpdb; return $wpdb->prefix . 'tgf5_community'; }
function tgf5_activate(): void {
    global $wpdb;
    require_once ABSPATH . 'wp-admin/includes/upgrade.php';
    $table = tgf5_table();
    $collation = $wpdb->get_charset_collate();
    dbDelta("CREATE TABLE {$table} (
      id char(32) NOT NULL,
      kind varchar(12) NOT NULL,
      alias varchar(96) NOT NULL,
      created datetime NOT NULL,
      score double NOT NULL,
      profile_name varchar(240) NOT NULL,
      profile_shared tinyint(1) NOT NULL,
      tweak_ids longtext NOT NULL,
      cpu_class varchar(160) NOT NULL,
      gpu_class varchar(160) NOT NULL,
      windows_build varchar(6) NOT NULL,
      runs smallint unsigned NOT NULL,
      provider varchar(160) NOT NULL,
      delete_hash char(64) NOT NULL,
      PRIMARY KEY  (id),
      KEY board (kind,created)
    ) {$collation};");
}
register_activation_hook(__FILE__, 'tgf5_activate');

function tgf5_error(string $code, string $message, int $status): WP_Error {
    return new WP_Error($code, $message, ['status' => $status]);
}
function tgf5_rate(string $action, int $limit): bool {
    $ip = $_SERVER['REMOTE_ADDR'] ?? '';
    if (!is_string($ip) || !filter_var($ip, FILTER_VALIDATE_IP)) { return false; }
    $bucket = (int) floor(time() / 3600);
    $key = 'tgf5_' . substr(hash_hmac('sha256', $action . '|' . $bucket . '|' . $ip, wp_salt('nonce')), 0, 40);
    $count = (int) get_transient($key);
    if ($count >= $limit) { return false; }
    set_transient($key, $count + 1, 2 * HOUR_IN_SECONDS);
    return true;
}
function tgf5_json(WP_REST_Request $request, array $fields) {
    $raw = $request->get_body();
    if (strlen($raw) > 16384) { return tgf5_error('too_large', 'Request too large.', 413); }
    $content = strtolower((string) $request->get_header('content-type'));
    if (strpos($content, 'application/json') !== 0) { return tgf5_error('content_type', 'JSON required.', 415); }
    $value = json_decode($raw, true);
    if (!is_array($value) || array_is_list($value) || json_last_error() !== JSON_ERROR_NONE) { return tgf5_error('invalid_json', 'JSON object required.', 400); }
    $keys = array_keys($value); sort($keys); sort($fields);
    if ($keys !== $fields) { return tgf5_error('invalid_fields', 'Unexpected or missing fields.', 400); }
    return $value;
}
function tgf5_text($value, int $min, int $max): bool {
    if (!is_string($value) || !preg_match('//u', $value)) { return false; }
    $length = preg_match_all('/./us', $value) + preg_match_all('/[\x{10000}-\x{10FFFF}]/u', $value);
    return $length >= $min && $length <= $max && preg_match('/^[\p{L}\p{M}\p{N} _\-]*$/uD', $value) === 1 && trim($value) === $value && strpos($value, '..') === false && !preg_match('/(?:^|\s)(?:www\.|[\p{L}\p{N}-]+\.[\p{L}]{2,})(?:\s|$)/iu', $value);
}
function tgf5_allowlist() {
    $path = __DIR__ . '/ids.json';
    if (!is_readable($path) || filesize($path) > 1048576) { return false; }
    $data = json_decode((string) file_get_contents($path), true);
    if (!is_array($data) || !array_is_list($data) || count($data) > 10000) { return false; }
    $set = [];
    foreach ($data as $id) {
        if (!is_string($id) || !preg_match('/\ATGF-[A-Z0-9-]{1,100}\z/D', $id) || isset($set[$id])) { return false; }
        $set[$id] = true;
    }
    return $set;
}
// A different board per platform and benchmark keeps scores in comparable units.
// The existing table allows up to 12 characters in kind.
const TGF5_BOARD_PATTERN = 'system|cpu|dns|profile|(?:lnx|mac)_(?:cpu|memory|disk|dns|profile)';
function tgf5_kind($kind): bool {
    return is_string($kind) && preg_match('/\A(?:'.TGF5_BOARD_PATTERN.')\z/D', $kind) === 1;
}

// Verified against the compiled desktop catalog in desktop/app_test.go.
const TGF5_DESKTOP_IDS = [
    'lnx' => [
        'kde.dolphin.archives',
        'kde.dolphin.auto-expand',
        'kde.dolphin.close-confirm',
        'kde.dolphin.close-tab-button',
        'kde.dolphin.editableurl',
        'kde.dolphin.enlarge-previews',
        'kde.dolphin.external-tab',
        'kde.dolphin.filterbar',
        'kde.dolphin.fullpath',
        'kde.dolphin.hide-trash-files',
        'kde.dolphin.inline-rename',
        'kde.dolphin.lock-panels',
        'kde.dolphin.new-tab-next',
        'kde.dolphin.paste-bar',
        'kde.dolphin.selection-toggle',
        'kde.dolphin.split-view',
        'kde.dolphin.tabs',
        'kde.dolphin.terminal-confirm',
        'kde.dolphin.titlepath',
        'kde.dolphin.tooltips',
        'kde.dolphin.zoom-slider',
        'linux.files.create-link',
        'linux.files.detailed-time',
        'linux.files.hidden',
        'linux.files.list-view',
        'linux.files.location-entry',
        'linux.files.mouse-buttons',
        'linux.files.no-content-search',
        'linux.files.no-drag-open',
        'linux.files.sort-folders',
        'linux.focus.clock-24h',
        'linux.focus.clock-date',
        'linux.focus.clock-seconds',
        'linux.focus.dark-style',
        'linux.focus.night-light',
        'linux.focus.weekday',
        'linux.input.cursor-no-blink',
        'linux.input.locate-pointer',
        'linux.input.middle-paste-off',
        'linux.input.mouse-middle',
        'linux.input.remember-numlock',
        'linux.input.touchpad-edge',
        'linux.input.touchpad-natural',
        'linux.input.touchpad-tap',
        'linux.input.touchpad-two-finger',
        'linux.input.touchpad-typing',
        'linux.motion.animations',
        'linux.motion.overlay-scrolling',
        'linux.power.balanced',
        'linux.power.battery-percent',
        'linux.privacy.notifications',
        'linux.privacy.recent',
        'linux.workspace.dynamic',
        'linux.workspace.edge-tiling',
        'linux.workspace.hot-corners-off',
        'linux.workspace.primary-only',
    ],
    'mac' => [
        'mac.activity.refresh-two-seconds',
        'mac.dock.animation',
        'mac.dock.autohide',
        'mac.dock.indicators',
        'mac.dock.left',
        'mac.dock.magnification',
        'mac.dock.minimize-app',
        'mac.dock.recents',
        'mac.dock.scale-effect',
        'mac.dock.scroll-open',
        'mac.dock.small-icons',
        'mac.finder.column-autosize',
        'mac.finder.desktop',
        'mac.finder.desktop-folders-first',
        'mac.finder.extensions',
        'mac.finder.external-drives',
        'mac.finder.folders-first',
        'mac.finder.hard-drives',
        'mac.finder.hidden',
        'mac.finder.list-view',
        'mac.finder.mounted-servers',
        'mac.finder.pathbar',
        'mac.finder.recent-tags',
        'mac.finder.removable-media',
        'mac.finder.search-current',
        'mac.finder.statusbar',
        'mac.finder.title-path',
        'mac.finder.trash-warning',
        'mac.finder.warnings',
        'mac.input.key-repeat',
        'mac.input.no-auto-capital',
        'mac.input.no-autocorrect',
        'mac.input.no-double-space-period',
        'mac.keyboard.fullaccess',
        'mac.screenshot.date',
        'mac.screenshot.format',
        'mac.screenshot.shadow',
        'mac.screenshot.thumbnail',
        'mac.spaces.group-apps',
        'mac.spaces.keep-order',
        'mac.textedit.plain-text',
        'mac.textedit.straight-quotes',
        'mac.workspace.keep-windows',
    ],
];
function tgf5_desktop_fields(array $d, string $test): bool {
    if ($d['windowsBuild'] !== '' || $d['cpuClass'] !== '' || $d['gpuClass'] !== '') { return false; }
    if (!preg_match('/\A[A-Za-z0-9 _-]+\z/D', $d['alias']) || !preg_match('/\A[A-Za-z0-9 _-]*\z/D', $d['profileName'])) { return false; }
    if ($d['profileShared'] && !preg_match('/[A-Za-z0-9]/', $d['profileName'])) { return false; }
    if ($test === 'profile' && $d['runs'] !== 1) { return false; }
    if ($test !== 'profile' && $d['score'] <= 0) { return false; }
    if ($test !== 'dns') { return $d['provider'] === ''; }
    return in_array($d['provider'], ['System','Cloudflare','Google','Quad9 unfiltered','Cloudflare family','CleanBrowsing family'], true);
}

function tgf5_share(WP_REST_Request $request) {
    global $wpdb;
    if (!tgf5_rate('share', 30)) { return tgf5_error('rate_limit', 'Rate limit reached.', 429); }
    $d = tgf5_json($request, ['kind','alias','score','profileName','profileShared','tweakIds','cpuClass','gpuClass','windowsBuild','runs','provider','deleteHash']);
    if (is_wp_error($d)) { return $d; }
    if (!tgf5_kind($d['kind']) || !tgf5_text($d['alias'],2,24) || trim($d['alias']) !== $d['alias'] || !preg_match('/[\p{L}\p{N}]/u', $d['alias'])) { return tgf5_error('invalid_identity', 'Invalid kind or alias.', 400); }
    [$platform, $test] = str_contains($d['kind'], '_') ? explode('_', $d['kind'], 2) : ['win', $d['kind']];
    $desktop = $platform !== 'win';
    $limits = ['system'=>5000,'cpu'=>$desktop ? 10000000 : 1000,'memory'=>10000000,'disk'=>10000000,'dns'=>60000,'profile'=>0];
    if ((!is_int($d['score']) && !is_float($d['score'])) || !is_finite((float)$d['score']) || $d['score'] < 0 || $d['score'] > $limits[$test]) { return tgf5_error('invalid_score', 'Invalid score.', 400); }
    if (!is_bool($d['profileShared']) || !is_array($d['tweakIds']) || !array_is_list($d['tweakIds']) || !tgf5_text($d['profileName'],0,60) || !tgf5_text($d['cpuClass'],0,40) || !tgf5_text($d['gpuClass'],0,40) || !tgf5_text($d['provider'],0,40) || !is_string($d['windowsBuild']) || (!$desktop && !preg_match('/\A[0-9]{4,6}\z/D',$d['windowsBuild'])) || !is_int($d['runs']) || $d['runs'] < 1 || $d['runs'] > 1000) { return tgf5_error('invalid_data', 'Invalid report fields.', 400); }
    if ($desktop && !tgf5_desktop_fields($d, $test)) { return tgf5_error('invalid_data', 'Invalid desktop fields.', 400); }
    if (!$d['profileShared'] && ($d['profileName'] !== '' || count($d['tweakIds']) !== 0 || $test === 'profile')) { return tgf5_error('consent_required', 'Profile sharing requires consent.', 400); }
    if ($d['profileShared']) {
        if (trim($d['profileName']) === '' || count($d['tweakIds']) < 1 || count($d['tweakIds']) > 300) { return tgf5_error('invalid_profile', 'Profile name and tweak IDs required.', 400); }
        $allowed = $desktop ? array_fill_keys(TGF5_DESKTOP_IDS[$platform], true) : tgf5_allowlist(); if ($allowed === false) { return tgf5_error('allowlist_missing', 'Profile allowlist unavailable.', 503); }
        $seen=[]; foreach ($d['tweakIds'] as $id) { if (!is_string($id) || !isset($allowed[$id]) || isset($seen[$id])) { return tgf5_error('invalid_tweaks', 'Invalid or duplicate tweak ID.', 400); } $seen[$id]=true; }
    }
    if (!is_string($d['deleteHash']) || !preg_match('/\A[a-f0-9]{64}\z/D', $d['deleteHash'])) {
        return tgf5_error('invalid_hash', 'Invalid removal receipt.', 400);
    }
    $id=substr(hash('sha256','tgf5-id:'.$d['deleteHash']),0,32);
    $row=['id'=>$id,'kind'=>$d['kind'],'alias'=>$d['alias'],'created'=>gmdate('Y-m-d H:i:s'),'score'=>(float)$d['score'],'profile_name'=>$d['profileName'],'profile_shared'=>$d['profileShared']?1:0,'tweak_ids'=>wp_json_encode($d['tweakIds']),'cpu_class'=>$d['cpuClass'],'gpu_class'=>$d['gpuClass'],'windows_build'=>$d['windowsBuild'],'runs'=>$d['runs'],'provider'=>$d['provider'],'delete_hash'=>$d['deleteHash']];
    if ($wpdb->insert(tgf5_table(), $row, ['%s','%s','%s','%s','%f','%s','%d','%s','%s','%s','%s','%d','%s','%s']) !== 1) { return tgf5_error('storage', 'Report could not be saved.', 500); }
    $response = new WP_REST_Response(['ok'=>true,'id'=>$id], 201);
    $response->header('Cache-Control', 'private, no-store');
    return $response;
}
function tgf5_remove(WP_REST_Request $request) {
    global $wpdb;
    if (!tgf5_rate('remove', 60)) { return tgf5_error('rate_limit', 'Rate limit reached.', 429); }
    $d=tgf5_json($request,['id','deleteToken']); if(is_wp_error($d)){return $d;}
    if(!is_string($d['id']) || !preg_match('/\A[a-f0-9]{32}\z/D',$d['id']) || !is_string($d['deleteToken']) || !preg_match('/\A[a-f0-9]{64}\z/D',$d['deleteToken'])){return tgf5_error('invalid_token','Invalid ID or token.',400);}
    $table=tgf5_table();$hash=$wpdb->get_var($wpdb->prepare("SELECT delete_hash FROM {$table} WHERE id = %s",$d['id']));
    if ($wpdb->last_error) { return tgf5_error('storage', 'Report lookup failed.', 500); }
    $proof = hash('sha256', $d['deleteToken']);
    // A client may have lost the response after deletion. Only the matching
    // local receipt can confirm the absence of its own entry on a later request.
    if ($hash === null && hash_equals($d['id'], substr(hash('sha256', 'tgf5-id:' . $proof), 0, 32))) {
        return ['ok' => true];
    }
    if (!is_string($hash) || !hash_equals($hash, $proof)) { return tgf5_error('not_found', 'Report or token not found.', 404); }
    $deleted=$wpdb->query($wpdb->prepare("DELETE FROM {$table} WHERE id = %s AND delete_hash = %s",$d['id'],$hash));
    if($deleted !== 1){return tgf5_error('storage','Report could not be removed.',500);}
    return ['ok'=>true];
}
function tgf5_boards(WP_REST_Request $request) {
    global $wpdb;
    if (!tgf5_rate('boards', 300)) { return tgf5_error('rate_limit', 'Rate limit reached.', 429); }
    $kind=(string)$request['kind'];$period=$request->get_param('period') ?? 'all';$raw=$request->get_param('limit') ?? '50';
    if(!tgf5_kind($kind) || !is_string($period) || !in_array($period,['week','month','all'],true) || !is_scalar($raw) || !preg_match('/\A[0-9]{1,3}\z/D',(string)$raw) || (int)$raw<1 || (int)$raw>100){return tgf5_error('invalid_query','Invalid board query.',400);}
    $test=str_contains($kind,'_') ? explode('_',$kind,2)[1] : $kind;
    $table=tgf5_table();$sort=$test==='dns'?'score ASC, created DESC':($test==='profile'?'created DESC':'score DESC, created DESC');
    $cutoff=$period==='week'?gmdate('Y-m-d H:i:s',time()-7*DAY_IN_SECONDS):($period==='month'?gmdate('Y-m-d H:i:s',time()-30*DAY_IN_SECONDS):'1970-01-01 00:00:00');
    $sql=$wpdb->prepare("SELECT id,kind,alias,created,score,profile_name,profile_shared,tweak_ids,cpu_class,gpu_class,windows_build,runs,provider FROM {$table} WHERE kind=%s AND created >= %s ORDER BY {$sort}, id ASC LIMIT %d",$kind,$cutoff,(int)$raw);
    $data=$wpdb->get_results($sql,ARRAY_A);if(!is_array($data) || $wpdb->last_error){return tgf5_error('storage','Board unavailable.',500);}
    $rows=[];foreach($data as $i=>$r){$shared=(bool)$r['profile_shared'];$rows[]=['id'=>$r['id'],'kind'=>$r['kind'],'alias'=>$r['alias'],'date'=>gmdate('Y-m-d\TH:i:s\Z',strtotime($r['created'].' UTC')),'rank'=>$i+1,'score'=>(float)$r['score'],'profileName'=>$shared?$r['profile_name']:'','profileShared'=>$shared,'tweakIds'=>$shared?(json_decode($r['tweak_ids'],true) ?: []):[],'cpuClass'=>$r['cpu_class'],'gpuClass'=>$r['gpu_class'],'windowsBuild'=>$r['windows_build'],'runs'=>(int)$r['runs'],'provider'=>$r['provider']];}
    $response = new WP_REST_Response(['ok'=>true,'rows'=>$rows], 200);
    $response->header('Cache-Control','no-store');
    return $response;
}
add_action('rest_api_init', function(): void {
    register_rest_route('tgf5/v1','/boards/(?P<kind>'.TGF5_BOARD_PATTERN.')',['methods'=>'GET','callback'=>'tgf5_boards','permission_callback'=>'__return_true']);
    register_rest_route('tgf5/v1','/share',['methods'=>'POST','callback'=>'tgf5_share','permission_callback'=>'__return_true']);
    register_rest_route('tgf5/v1','/remove',['methods'=>'POST','callback'=>'tgf5_remove','permission_callback'=>'__return_true']);
});
add_action('admin_menu',function(): void {add_management_page('TGF5 Community','TGF5 Community','manage_options','tgf5-community','tgf5_admin');});
function tgf5_admin(): void {
    global $wpdb;if(!current_user_can('manage_options')){wp_die('Forbidden',403);}
    $table=tgf5_table();$rows=$wpdb->get_results("SELECT id,kind,alias,created,score,profile_name FROM {$table} ORDER BY created DESC LIMIT 100",ARRAY_A);
    echo '<div class="wrap"><h1>TGF5 Community</h1><p>Selbst gemeldete Werte. Die neuesten 100 Einträge.</p><table class="widefat striped"><thead><tr><th>Zeit (UTC)</th><th>Art</th><th>Alias</th><th>Wert</th><th>Profil</th><th>Moderation</th></tr></thead><tbody>';
    foreach((array)$rows as $row){echo '<tr>';foreach(['created','kind','alias','score','profile_name'] as $key){echo '<td>'.esc_html((string)$row[$key]).'</td>';}
      echo '<td><form method="post" action="'.esc_url(admin_url('admin-post.php')).'"><input type="hidden" name="action" value="tgf5_moderate"><input type="hidden" name="id" value="'.esc_attr($row['id']).'">';wp_nonce_field('tgf5_moderate_'.$row['id']);submit_button('Entfernen','delete','submit',false);echo '</form></td></tr>';}
    echo '</tbody></table></div>';
}
add_action('admin_post_tgf5_moderate',function(): void {
    global $wpdb;if(!current_user_can('manage_options')){wp_die('Forbidden',403);}
    $id=isset($_POST['id'])?sanitize_text_field(wp_unslash($_POST['id'])):'';
    if(!preg_match('/\A[a-f0-9]{32}\z/D',$id)){wp_die('Invalid ID',400);}
    check_admin_referer('tgf5_moderate_'.$id);
    $table=tgf5_table();$wpdb->query($wpdb->prepare("DELETE FROM {$table} WHERE id = %s",$id));
    wp_safe_redirect(admin_url('tools.php?page=tgf5-community'));exit;
});
