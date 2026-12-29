<?php
/**
 * Plugin Name: TGF Tuning Pack 5.0 Release
 * Description: Ergänzt die Tuning-Pack-Seite um die 5.0-Release-Links. Deaktivieren entfernt alle Ergänzungen.
 * Version: 1.0.0
 * Requires PHP: 8.4
 */
if (!defined('ABSPATH')) { exit; }
add_action('wp_enqueue_scripts', static function (): void {
    if (!is_page('tuning-pack')) { return; }
    $base = plugin_dir_url(__FILE__);
    wp_enqueue_style('tgf5-release', $base . 'release.css', array(), '1.0.0');
    wp_enqueue_script('tgf5-release', $base . 'release.js', array(), '1.0.0', true);
});
