<?php
/**
 * Plugin Name: TGF Tuning Pack 5.0 Release
 * Description: Ergänzt die Tuning-Pack-Seite um die 5.0-Release-Links. Deaktivieren entfernt alle Ergänzungen.
 * Version: 1.2.0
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
// The GitHub wall also imports the public repository. While the release is
// featured on the front page, reserve that single slot for the direct link.
add_filter('tgf/github_skip', static function ($skip): array {
    $skip = (array) $skip;
    if (is_front_page() && function_exists('TGF\\upcoming')
        && in_array('TGF Tuning Pack 5', array_column(\TGF\upcoming(), 0), true)) {
        $skip[] = 'TheGeekFreaks-TuningPack-5.0';
    }
    return $skip;
});

add_action('wp_enqueue_scripts', static function (): void {
    $base = plugin_dir_url(__FILE__);
    if (is_page('tuning-pack')) {
        wp_enqueue_style('tgf5-release', $base . 'release.css', [], '1.2.0');
        wp_enqueue_script('tgf5-release', $base . 'release.js', [], '1.2.0', true);
    } elseif (is_single('tgf-tuning-pack-5-0')) {
        wp_enqueue_style('tgf5-release', $base . 'release.css', [], '1.2.0');
    }
});

// The page template places all six links directly below the hero. An older theme
// can still use the footer fallback and the small enhancement in release.js.
function tgf5_release_render(): void {
    if (!is_page('tuning-pack')) { return; }
    $base = 'https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/';
    $groups = [
        ['Windows 10 & 11', 'x64', 'Die EXE startet direkt. Beim ZIP zuerst alles entpacken und TGF5.exe öffnen.', ['EXE · x64'=>'.exe', 'ZIP · x64'=>'.zip']],
        ['Linux', 'tar.gz', 'Archiv entpacken. Starte ./tgf5 ohne sudo im entpackten Ordner.', ['x64'=>'-Linux-amd64.tar.gz', 'ARM64'=>'-Linux-arm64.tar.gz']],
        ['macOS', 'ZIP', 'Archiv entpacken und die App öffnen. Den Chip findest du unter „Über diesen Mac“.', ['Apple Silicon'=>'-macOS-arm64.zip', 'Intel'=>'-macOS-amd64.zip']],
    ];
    ?>
    <div class="tgf5-shell">
        <section id="tgf5-release" class="tgf5-release" aria-labelledby="tgf5-release-title">
            <div class="tgf5-release__head">
                <div>
                    <p class="eyebrow">Downloads · Version 5.0</p>
                    <h2 class="h2 gh" id="tgf5-release-title">Wähle dein System</h2>
                </div>
                <a class="tgf5-release__link" href="<?php echo esc_url($base.'tag/v5.0'); ?>">Release und SHA-256-Prüfsummen ↗</a>
            </div>
            <div class="tgf5-platforms">
            <?php foreach ($groups as [$os, $format, $tip, $choices]) : ?>
                <section class="tgf5-platform">
                    <div class="tgf5-platform__head">
                        <h3><?php echo esc_html($os); ?></h3>
                        <span><?php echo esc_html($format); ?></span>
                    </div>
                    <p><?php echo esc_html($tip); ?></p>
                    <div class="tgf5-actions">
                        <?php foreach ($choices as $label => $suffix) : ?>
                            <a class="tgf5-download" aria-label="<?php echo esc_attr($os.' '.$label.' herunterladen'); ?>" href="<?php echo esc_url($base.'download/v5.0/TGF-Tuning-Pack-5.0'.$suffix); ?>"><span aria-hidden="true">↓</span><?php echo esc_html($label); ?></a>
                        <?php endforeach; ?>
                    </div>
                </section>
            <?php endforeach; ?>
            </div>
            <p class="tgf5-release__note"><strong>Vor dem Start</strong> · Die Windows-Ausgabe ist noch nicht digital signiert. Die Mac-App ist nicht von Apple notarisiert. Prüfe Quelle und SHA-256. Sichere wichtige Daten vor Änderungen.</p>
        </section>
    </div>
    <?php
}
add_action('tgf5_release_downloads', 'tgf5_release_render');
add_action('wp_footer', static function (): void {
    if (!did_action('tgf5_release_downloads')) { tgf5_release_render(); }
}, 5);
