<?php
/**
 * Plugin Name: Fashion Adda Mobile API Bridge
 * Description: Helper endpoints for the Fashion Adda Android app: site config (banners, page links), checkout hand-off from the app cart, AI chat assistant (Settings > Fashion Adda App AI), plus read-only account endpoints. Requires WooCommerce.
 * Version: 1.4.1
 * Requires PHP: 7.4
 */
if (!defined('ABSPATH')) exit;

final class Fashion_Adda_Mobile_API {
    const NS = 'fashion-adda-mobile/v1';
    const VERSION = '1.4.1';

    public static function boot() {
        add_action('rest_api_init', [__CLASS__, 'routes']);
        add_action('template_redirect', [__CLASS__, 'handoff'], 1);
    }

    public static function routes() {
        register_rest_route(self::NS, '/health', [
            'methods' => 'GET', 'callback' => [__CLASS__, 'health'], 'permission_callback' => '__return_true'
        ]);
        register_rest_route(self::NS, '/config', [
            'methods' => 'GET', 'callback' => [__CLASS__, 'config'], 'permission_callback' => '__return_true'
        ]);
        register_rest_route(self::NS, '/categories', [
            'methods' => 'GET', 'callback' => [__CLASS__, 'categories'], 'permission_callback' => '__return_true'
        ]);
        register_rest_route(self::NS, '/me', [
            'methods' => 'GET', 'callback' => [__CLASS__, 'me'], 'permission_callback' => [__CLASS__, 'logged_in']
        ]);
        register_rest_route(self::NS, '/orders', [
            'methods' => 'GET', 'callback' => [__CLASS__, 'orders'], 'permission_callback' => [__CLASS__, 'logged_in']
        ]);
        register_rest_route(self::NS, '/seller/status', [
            'methods' => 'GET', 'callback' => [__CLASS__, 'seller_status'], 'permission_callback' => [__CLASS__, 'logged_in']
        ]);
        register_rest_route(self::NS, '/seller/products', [
            'methods' => 'GET', 'callback' => [__CLASS__, 'seller_products'], 'permission_callback' => [__CLASS__, 'is_seller']
        ]);
        register_rest_route(self::NS, '/product-options/(?P<id>\d+)', [
            'methods' => 'GET', 'callback' => [__CLASS__, 'product_options'], 'permission_callback' => '__return_true'
        ]);
    }

    /**
     * Top-level product categories for the app home screen.
     * Image = the category thumbnail; if the category has none, the featured image of one of its products,
     * so the app never shows an empty circle.
     */
    public static function categories() {
        if (!taxonomy_exists('product_cat')) return new WP_REST_Response([], 200);
        $cached = get_transient('fa_mobile_cats_v1');
        if (is_array($cached)) return new WP_REST_Response($cached, 200);
        $terms = get_terms(['taxonomy' => 'product_cat', 'hide_empty' => true, 'parent' => 0, 'number' => 40, 'orderby' => 'name']);
        $out = [];
        if (is_array($terms)) foreach ($terms as $t) {
            $img_id = (int) get_term_meta($t->term_id, 'thumbnail_id', true);
            $img = $img_id ? (string) wp_get_attachment_image_url($img_id, 'medium') : '';
            if ($img === '') {
                $ids = get_posts([
                    'post_type' => 'product', 'post_status' => 'publish', 'numberposts' => 1, 'fields' => 'ids',
                    'tax_query' => [['taxonomy' => 'product_cat', 'field' => 'term_id', 'terms' => (int) $t->term_id]],
                    'meta_query' => [['key' => '_thumbnail_id', 'compare' => 'EXISTS']],
                ]);
                if ($ids) $img = (string) get_the_post_thumbnail_url($ids[0], 'medium');
            }
            $out[] = [
                'id' => (int) $t->term_id, 'name' => html_entity_decode($t->name, ENT_QUOTES, 'UTF-8'),
                'slug' => $t->slug, 'count' => (int) $t->count, 'parent' => 0, 'image' => $img,
            ];
        }
        set_transient('fa_mobile_cats_v1', $out, 10 * MINUTE_IN_SECONDS);
        return new WP_REST_Response($out, 200);
    }

    /** Meta may be an array, a JSON string, or a comma / line separated string: accept all of them. */
    private static function parse_list($v) {
        if (is_string($v)) {
            $t = trim($v);
            if ($t === '') return [];
            $j = json_decode($t, true);
            if (is_array($j)) return $j;
            return preg_split('/\s*[,\n|]\s*/', $t, -1, PREG_SPLIT_NO_EMPTY);
        }
        return is_array($v) ? $v : [];
    }

    /** Size / Color options the marketplace plugin saved on a product, normalised. */
    private static function read_options($pid) {
        $sizes = [];
        foreach (self::parse_list(get_post_meta($pid, '_fabm_sizes', true)) as $s) {
            if (is_scalar($s) && trim((string) $s) !== '') $sizes[] = sanitize_text_field((string) $s);
        }
        $colors = [];
        foreach (self::parse_list(get_post_meta($pid, '_fabm_colors', true)) as $c) {
            if (is_string($c)) $c = ['name' => $c];
            if (!is_array($c)) continue;
            $name = $c['name'] ?? ($c['label'] ?? ($c['color'] ?? ''));
            if (!is_scalar($name) || trim((string) $name) === '') continue;
            $raw_img = $c['img'] ?? ($c['image'] ?? 0);
            $hex = trim((string) ($c['hex'] ?? ($c['code'] ?? '')));
            if ($hex !== '' && $hex[0] !== '#') $hex = '#' . $hex;
            $colors[] = [
                'name' => sanitize_text_field((string) $name),
                'hex' => sanitize_hex_color($hex) ?: '#cccccc',
                'img' => is_numeric($raw_img) ? absint($raw_img) : 0,
                'img_url' => (is_string($raw_img) && !is_numeric($raw_img)) ? esc_url_raw($raw_img) : '',
            ];
        }
        return ['sizes' => $sizes, 'colors' => $colors];
    }

    /** Public product options saved by the Fashion Adda marketplace plugin. Add ?debug=1 to see what is stored. */
    public static function product_options($request) {
        if (!function_exists('wc_get_product')) return new WP_Error('fa_wc_missing', 'WooCommerce is not available.', ['status' => 503]);
        $id = absint($request['id']);
        $product = wc_get_product($id);
        if (!$product || ($product->get_status() !== 'publish' && !current_user_can('edit_post', $id))) {
            return new WP_Error('fa_product_not_found', 'Product not found.', ['status' => 404]);
        }
        $pid = $product->is_type('variation') ? $product->get_parent_id() : $id;
        $o = self::read_options($pid);
        $colors = [];
        foreach ($o['colors'] as $c) {
            $img = $c['img'] ? (string) wp_get_attachment_image_url($c['img'], 'large') : $c['img_url'];
            $colors[] = ['name' => $c['name'], 'hex' => $c['hex'], 'image' => (string) $img];
        }
        $out = ['product_id' => $id, 'sizes' => array_values($o['sizes']), 'colors' => $colors];
        if (!empty($request['debug'])) {
            $keys = array_keys((array) get_post_meta($pid));
            $out['debug'] = [
                'meta_keys' => array_values(array_filter($keys, function ($k) { return (bool) preg_match('/fabm|size|colou?r/i', (string) $k); })),
                'sizes_meta_type' => gettype(get_post_meta($pid, '_fabm_sizes', true)),
                'colors_meta_type' => gettype(get_post_meta($pid, '_fabm_colors', true)),
                'plugin_version' => self::VERSION,
            ];
        }
        $resp = new WP_REST_Response($out, 200);
        $resp->header('Cache-Control', 'no-store, max-age=0'); // never serve stale options from a CDN
        return $resp;
    }

    /** True when the request comes from the Android app (its User-Agent ends with FashionAddaApp/x.y). */
    private static function is_app_request() {
        return isset($_SERVER['HTTP_USER_AGENT']) && false !== strpos((string) $_SERVER['HTTP_USER_AGENT'], 'FashionAddaApp');
    }

    /** Stops the Store API add-to-cart request with a readable message (no-op if the class is missing). */
    private static function route_error($code, $message) {
        foreach (['Automattic\\WooCommerce\\StoreApi\\Exceptions\\RouteException', 'Automattic\\WooCommerce\\Blocks\\StoreApi\\Exceptions\\RouteException'] as $cls) {
            if (class_exists($cls)) throw new $cls($code, $message, 400);
        }
    }

    /**
     * Checks the chosen Size / Color against what the marketplace plugin saved on the product.
     * Returns [cart_item_data, error_message]. Only valid values ever reach the cart.
     */
    private static function option_item_data($pid, $size, $color) {
        $o = self::read_options($pid);
        $sizes = $o['sizes'];
        $colors = $o['colors'];
        $data = [];
        $error = '';
        if ($sizes) {
            if ($size !== '' && in_array($size, $sizes, true)) $data['fabm_size'] = $size;
            else $error = 'Please select a size. (received: ' . ($size === '' ? 'nothing' : $size) . ')';
        }
        if ($colors) {
            $found = false;
            foreach ($colors as $c) {
                if (strcasecmp((string) $c['name'], $color) === 0) {
                    $data['fabm_color'] = $c['name'];
                    $data['fabm_color_img'] = (int) $c['img'];
                    $found = true;
                    break;
                }
            }
            if (!$found && $error === '') $error = 'Please select a color. (received: ' . ($color === '' ? 'nothing' : $color) . ')';
        }
        return [$data, $error];
    }

    /**
     * The website's add-to-cart validators (marketplace plugin) read Size / Color from the submitted form
     * ($_POST / $_REQUEST). The app sends JSON, so copy the already-validated choice into those arrays.
     */
    private static function expose_options_to_form($data) {
        $map = [];
        if (isset($data['fabm_size'])) { $map['fabm_size'] = $data['fabm_size']; $map['size'] = $data['fabm_size']; }
        if (isset($data['fabm_color'])) { $map['fabm_color'] = $data['fabm_color']; $map['color'] = $data['fabm_color']; }
        if (isset($data['fabm_color_img'])) $map['fabm_color_img'] = $data['fabm_color_img'];
        foreach ($map as $k => $v) { $_POST[$k] = $v; $_REQUEST[$k] = $v; }
    }

    public static function add_mobile_options_to_cart($add_to_cart_data, $request) {
        $id = absint($add_to_cart_data['id'] ?? 0);
        $product = $id ? wc_get_product($id) : false;
        $pid = ($product && $product->is_type('variation')) ? $product->get_parent_id() : $id;
        $opts = $request instanceof WP_REST_Request ? $request->get_param('fashion_adda_options') : [];
        $opts = is_array($opts) ? $opts : [];
        $size = sanitize_text_field($opts['size'] ?? '');
        $color = sanitize_text_field($opts['color'] ?? '');
        $item_data = isset($add_to_cart_data['cart_item_data']) && is_array($add_to_cart_data['cart_item_data']) ? $add_to_cart_data['cart_item_data'] : [];
        $res = self::option_item_data($pid, $size, $color);
        // The app must not put a product in the bag without its required Size / Color.
        if ($res[1] !== '' && self::is_app_request()) {
            self::route_error('fa_options_required', $res[1]);
        }
        self::expose_options_to_form($res[0]);
        $add_to_cart_data['cart_item_data'] = array_merge($item_data, $res[0]);
        return $add_to_cart_data;
    }

    public static function health() {
        return new WP_REST_Response([
            'ok' => true,
            'site' => get_bloginfo('name'),
            'woocommerce' => class_exists('WooCommerce'),
            'api_version' => self::VERSION
        ], 200);
    }

    /** Public, non-sensitive data the app needs on start-up. */
    /**
     * Main navigation of the website (Hot Deals, Flash Sell, Our Sellers ...) so the app shows the same links.
     * Uses the WordPress menu when the theme has one; otherwise the well-known marketplace pages that really exist.
     */
    private static function menu_items() {
        $out = [];
        $locations = function_exists('get_nav_menu_locations') ? get_nav_menu_locations() : [];
        $menu_id = 0;
        foreach (['primary', 'main', 'header', 'primary-menu', 'main-menu'] as $loc) {
            if (!empty($locations[$loc])) { $menu_id = (int) $locations[$loc]; break; }
        }
        if (!$menu_id && is_array($locations)) {
            foreach ($locations as $mid) { if ($mid) { $menu_id = (int) $mid; break; } }
        }
        if (!$menu_id && function_exists('wp_get_nav_menus')) {
            $menus = wp_get_nav_menus();
            if ($menus) $menu_id = (int) $menus[0]->term_id;
        }
        if ($menu_id) {
            $items = wp_get_nav_menu_items($menu_id);
            if (is_array($items)) foreach ($items as $it) {
                if ((int) $it->menu_item_parent !== 0) continue;
                $title = trim(wp_strip_all_tags((string) $it->title));
                $url = esc_url_raw((string) $it->url);
                if ($title === '' || $url === '' || $url === '#') continue;
                $out[] = ['title' => $title, 'url' => $url];
                if (count($out) >= 14) break;
            }
        }
        if (!$out) {
            $candidates = [
                'Hot Deals' => ['hot-deals', 'hot-deal'],
                'Flash Sell' => ['flash-sell', 'flash-sale'],
                'Our Sellers' => ['our-sellers', 'sellers', 'vendors'],
                'About' => ['about', 'about-us'],
            ];
            foreach ($candidates as $title => $slugs) {
                foreach ($slugs as $slug) {
                    $pg = get_page_by_path($slug);
                    if ($pg && $pg->post_status === 'publish') { $out[] = ['title' => $title, 'url' => get_permalink($pg)]; break; }
                }
            }
        }
        return $out;
    }

    public static function config() {
        $account = function_exists('wc_get_page_permalink') ? wc_get_page_permalink('myaccount') : home_url('/my-account/');
        if (!$account) $account = home_url('/my-account/');
        $page = function ($slug, $fallback) {
            return function_exists('fab_page_url') ? fab_page_url($slug, $fallback) : home_url($fallback);
        };
        $terms = get_page_by_path('terms-and-conditions');

        $urls = [
            'home'             => home_url('/'),
            'shop'             => function_exists('wc_get_page_permalink') ? wc_get_page_permalink('shop') : home_url('/shop/'),
            'cart'             => function_exists('wc_get_cart_url') ? wc_get_cart_url() : home_url('/cart/'),
            'checkout'         => function_exists('wc_get_checkout_url') ? wc_get_checkout_url() : home_url('/checkout/'),
            'account'          => $account,
            'orders'           => function_exists('wc_get_endpoint_url') ? wc_get_endpoint_url('orders', '', $account) : trailingslashit($account) . 'orders/',
            'track'            => $page('track-order', '/track-order/'),
            'contact'          => $page('contact', '/contact/'),
            'seller_apply'     => $page('become-a-seller', '/become-a-seller/'),
            'seller_dashboard' => $page('seller-dashboard', '/seller-dashboard/'),
            'seller_login'     => add_query_arg('fabm_seller', '1', $account),
            'chat'             => function_exists('fab_chat_page_url') ? fab_chat_page_url() : $account,
            'privacy'          => (string) get_privacy_policy_url(),
            'terms'            => $terms ? get_permalink($terms) : '',
        ];

        // Home banners (same source as the website slider: theme option "fab_slides")
        $banners = [];
        $rows = get_option('fab_slides', []);
        if (is_array($rows)) {
            foreach ($rows as $r) {
                if (!is_array($r)) continue;
                if (empty($r['img']) && empty($r['img_m']) && empty($r['title']) && empty($r['sub'])) continue;
                $banners[] = [
                    'img'   => isset($r['img']) ? esc_url_raw($r['img']) : '',
                    'img_m' => isset($r['img_m']) ? esc_url_raw($r['img_m']) : '',
                    'url'   => isset($r['url']) ? esc_url_raw($r['url']) : '',
                    'title' => isset($r['title']) ? sanitize_text_field($r['title']) : '',
                    'sub'   => isset($r['sub']) ? sanitize_text_field($r['sub']) : '',
                    'btn'   => isset($r['btn']) ? sanitize_text_field($r['btn']) : '',
                ];
                if (count($banners) >= 6) break;
            }
        }

        $phone = trim((string) get_theme_mod('fab_phone', ''));
        if ($phone === '') $phone = '01636382064';
        $wa = preg_replace('/\D+/', '', (string) get_theme_mod('fab_whatsapp', ''));
        if ($wa === '') $wa = '8801636382064';
        $logo_id = (int) get_theme_mod('custom_logo');
        $logo = $logo_id ? wp_get_attachment_image_url($logo_id, 'full') : '';

        return new WP_REST_Response([
            'site_name' => get_bloginfo('name'),
            'logo'      => $logo ? $logo : '',
            'phone'     => $phone,
            'whatsapp'  => $wa,
            'free_ship_over' => (int) get_theme_mod('fab_free_ship_over', 0),
            'urls'      => $urls,
            'menu'      => self::menu_items(),
            'banners'   => $banners,
            'api_version' => self::VERSION,
        ], 200);
    }

    /**
     * Checkout hand-off: the app opens  https://site/?fa_app_cart=<base64url JSON>
     * The cart in the WebView session is replaced by the app cart, then the customer lands on Checkout.
     * Payload: {"i":[{"id":123,"q":2,"v":[["Size","6"]],"o":{"color":"Red","size":"M"}}],"c":["COUPON"]}
     * Prices always come from the server, nothing from the app is trusted for money.
     */
    public static function handoff() {
        if (!isset($_GET['fa_app_cart']) || !function_exists('WC')) return;
        if (!defined('DONOTCACHEPAGE')) define('DONOTCACHEPAGE', true);
        nocache_headers();

        $checkout = function_exists('wc_get_checkout_url') ? wc_get_checkout_url() : home_url('/checkout/');
        $raw  = (string) wp_unslash($_GET['fa_app_cart']);
        $json = base64_decode(strtr($raw, '-_', '+/'), true);
        $data = $json ? json_decode($json, true) : null;

        if (!is_array($data) || empty($data['i']) || !is_array($data['i'])) {
            wp_safe_redirect(function_exists('wc_get_cart_url') ? wc_get_cart_url() : home_url('/'));
            exit;
        }

        if (null === WC()->cart && function_exists('wc_load_cart')) wc_load_cart();
        if (null === WC()->cart) {
            wp_safe_redirect($checkout);
            exit;
        }
        if (WC()->session && !WC()->session->has_session()) {
            WC()->session->set_customer_session_cookie(true);
        }

        WC()->cart->empty_cart();
        foreach (array_slice($data['i'], 0, 50) as $it) {
            if (!is_array($it)) continue;
            $id  = isset($it['id']) ? absint($it['id']) : 0;
            $qty = isset($it['q']) ? max(1, min(99, absint($it['q']))) : 1;
            $p   = $id ? wc_get_product($id) : false;
            if (!$p || !$p->is_purchasable()) continue;

            $opts = isset($it['o']) && is_array($it['o']) ? $it['o'] : [];
            $color = sanitize_text_field($opts['color'] ?? '');
            $size = sanitize_text_field($opts['size'] ?? '');
            $pid = $p->is_type('variation') ? $p->get_parent_id() : $id;
            $res = self::option_item_data($pid, $size, $color);
            $item_data = $res[0]; // only values that really exist on the product
            if ($p->is_type('variation')) {
                $attrs = $p->get_variation_attributes();
                $given = [];
                if (!empty($it['v']) && is_array($it['v'])) {
                    foreach ($it['v'] as $pair) {
                        if (is_array($pair) && count($pair) >= 2) {
                            $given[strtolower(trim((string) $pair[0]))] = (string) $pair[1];
                        }
                    }
                }
                foreach ($attrs as $key => $val) {
                    if ($val !== '') continue; // fixed by the variation itself
                    $label = strtolower(wc_attribute_label(str_replace('attribute_', '', $key)));
                    if (isset($given[$label])) {
                        $attrs[$key] = (strpos($key, 'attribute_pa_') === 0) ? sanitize_title($given[$label]) : $given[$label];
                    }
                }
                WC()->cart->add_to_cart($p->get_parent_id(), $qty, $id, $attrs, $item_data);
            } else {
                WC()->cart->add_to_cart($id, $qty, 0, [], $item_data);
            }
        }

        if (!empty($data['c']) && is_array($data['c'])) {
            foreach (array_slice($data['c'], 0, 5) as $code) {
                $code = wc_format_coupon_code(sanitize_text_field((string) $code));
                if ($code !== '') WC()->cart->apply_coupon($code);
            }
        }
        if (function_exists('wc_clear_notices')) wc_clear_notices();

        wp_safe_redirect($checkout);
        exit;
    }

    public static function logged_in() {
        return is_user_logged_in() ? true : new WP_Error('fa_auth_required', 'Please sign in.', ['status' => 401]);
    }

    public static function is_seller() {
        if (!is_user_logged_in()) return new WP_Error('fa_auth_required', 'Please sign in.', ['status' => 401]);
        $user = wp_get_current_user();
        if (in_array('fabm_vendor', (array) $user->roles, true) || current_user_can('manage_woocommerce')) return true;
        return new WP_Error('fa_seller_required', 'Seller account required.', ['status' => 403]);
    }

    public static function me() {
        $u = wp_get_current_user();
        return [
            'id' => $u->ID, 'name' => $u->display_name, 'email' => $u->user_email,
            'roles' => array_values((array) $u->roles)
        ];
    }

    public static function orders() {
        if (!function_exists('wc_get_orders')) return new WP_Error('fa_wc_missing', 'WooCommerce is not available.', ['status' => 503]);
        $orders = wc_get_orders(['customer_id' => get_current_user_id(), 'limit' => 30, 'orderby' => 'date', 'order' => 'DESC']);
        $out = [];
        foreach ($orders as $order) {
            $out[] = [
                'id' => $order->get_id(),
                'number' => $order->get_order_number(),
                'status' => $order->get_status(),
                'currency' => $order->get_currency(),
                'total' => $order->get_total(),
                'date_created' => $order->get_date_created() ? $order->get_date_created()->date('c') : null,
                'items' => array_values(array_map(function ($item) {
                    return ['name' => $item->get_name(), 'quantity' => $item->get_quantity(), 'total' => $item->get_total()];
                }, $order->get_items()))
            ];
        }
        return $out;
    }

    public static function seller_status() {
        $u = wp_get_current_user();
        $seller = in_array('fabm_vendor', (array) $u->roles, true);
        return ['is_seller' => $seller, 'user_id' => $u->ID, 'roles' => array_values((array) $u->roles)];
    }

    public static function seller_products() {
        $products = wc_get_products(['status' => ['publish', 'pending', 'draft'], 'limit' => 50, 'author' => get_current_user_id()]);
        $out = [];
        foreach ($products as $p) {
            $out[] = [
                'id' => $p->get_id(), 'name' => $p->get_name(), 'status' => $p->get_status(),
                'price' => $p->get_price(), 'sku' => $p->get_sku()
            ];
        }
        return $out;
    }
}
add_filter('woocommerce_store_api_add_to_cart_data', ['Fashion_Adda_Mobile_API', 'add_mobile_options_to_cart'], 10, 2);
add_action('plugins_loaded', ['Fashion_Adda_Mobile_API', 'boot']);
require_once __DIR__ . '/ai-chat.php';
add_action('plugins_loaded', ['Fashion_Adda_Mobile_AI', 'boot']);
