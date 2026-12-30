<?php
/**
 * Plugin Name: TGF Tuning Pack 5.0 Release
 * Description: Ergänzt die Tuning-Pack-Seite um die 5.0-Release-Links. Deaktivieren entfernt alle Ergänzungen.
 * Version: 1.1.0
 * Requires PHP: 8.4
 */
if (!defined('ABSPATH')) { exit; }

// The theme gives every upcoming project a fixed “Kommt bald” badge.
// Replace only the named placeholder and leave other projects untouched.
add_action('template_redirect', static function (): void {
    if (!is_front_page() || is_feed() || is_preview() || is_customize_preview()) { return; }
    ob_start(static function (string $html): string {
        $pattern = '~<a class="repo soon rv"[^>]*><span class="tag"><i[^>]*></i>Kommt bald</span><b>TGF Tuning Pack 5</b><p>[^<]*</p><small>[^<]*</small></a>~u';
        $card = '<a class="repo rv" href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0">'
              . '<span class="tag"><i class="lang" style="--c:var(--or)"></i>Jetzt verfügbar</span>'
              . '<b>TGF Tuning Pack 5.0</b><p>Tweaks, Benchmarks und geteilte Profile für Windows, Linux und macOS.</p>'
              . '<small>Zum Release auf GitHub ↗</small></a>';
        return preg_replace($pattern, $card, $html, 1) ?? $html;
    });
});
add_action('wp_enqueue_scripts', static function (): void {
    if (!is_page('tuning-pack')) { return; }
    $base = plugin_dir_url(__FILE__);
    wp_enqueue_style('tgf5-release', $base . 'release.css', array(), '1.1.0');
    wp_enqueue_script('tgf5-release', $base . 'release.js', array(), '1.1.0', true);
});

// Keep all download links in the initial response, including when JavaScript is off.
add_action('wp_footer', static function (): void {
    if (!is_page('tuning-pack')) { return; }
    $base = 'https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/';
    $groups = [
        'Windows 10 & 11' => ['EXE · x64'=>'.exe', 'ZIP · x64'=>'.zip'],
        'Linux' => ['x64'=>'-Linux-amd64.tar.gz', 'ARM64'=>'-Linux-arm64.tar.gz'],
        'macOS' => ['Apple Silicon'=>'-macOS-arm64.zip', 'Intel'=>'-macOS-amd64.zip'],
    ];
    ?>
    <div class="tgf5-shell">
        <section id="tgf5-release" class="tgf5-release" aria-labelledby="tgf5-release-title">
            <div class="tgf5-release__copy">
                <p class="tgf5-release__eyebrow">THE GEEK FREAKS · DOWNLOADS</p>
                <h2 class="tgf5-release__title" id="tgf5-release-title">TGF Tuning Pack 5.0</h2>
                <p class="tgf5-release__intro">Prüfe dein System, vergleiche Messwerte und entdecke die Profile der Community. Wähle die Version für dein Betriebssystem.</p>
                <?php foreach ($groups as $os => $choices) : ?>
                    <div class="tgf5-release__actions">
                        <strong><?php echo esc_html($os); ?></strong>
                        <?php foreach ($choices as $label => $suffix) : ?>
                            <a class="tgf5-release__button" aria-label="<?php echo esc_attr($os.' '.$label.' herunterladen'); ?>" href="<?php echo esc_url($base.'download/v5.0/TGF-Tuning-Pack-5.0'.$suffix); ?>"><?php echo esc_html($label); ?></a>
                        <?php endforeach; ?>
                    </div>
                <?php endforeach; ?>
                <p class="tgf5-release__note">Windows · Die EXE ist noch nicht digital signiert. Für die ZIP alle Dateien entpacken und TGF5.exe öffnen.</p>
                <p class="tgf5-release__note">Linux · Archiv entpacken und ./tgf5 starten. macOS · Die App ist nicht von Apple notarisiert. macOS kann den Start blockieren.</p>
                <a class="tgf5-release__textlink" href="<?php echo esc_url($base.'tag/v5.0'); ?>">Release und SHA-256-Prüfsummen auf GitHub</a>
            </div>
            <div class="tgf5-release__mark" aria-hidden="true"><span>TGF</span><strong>5.0</strong><span>TUNING PACK</span></div>
        </section>
    </div>
    <?php
}, 5);
