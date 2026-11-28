# Fashion Adda BD – Android App (Flutter)

Navy-blue native Android app for **https://fashionaddabd.com**

## App e ki ki ache

| Tab | Kaj |
|---|---|
| **Home** | Logo, search, auto-slide banner (dui pashe slim arrow), Fast Delivery / 24-7 Support strip, Categories, Flash Sale, New Arrivals, Top Rated |
| **Shop** | Search, category chips, sort, infinite scroll product grid |
| **Product page** | Gallery, price / old price / sale badge, Seller Dashboard custom Color swatches + Size chips, and WooCommerce variation select, quantity, **ADD TO BAG** ar **Buy now** |
| **Cart** | Quantity change, remove, coupon, total, **Proceed to Checkout** |
| **Messages** | Website er chat page (login korle kaj kore) |
| **Account** | My Account, My Orders, Track Order, Seller Zone (Become a Seller / Dashboard / Login), Call, WhatsApp, Privacy, Terms, **English / বাংলা** switch |

* Product, category, cart: native (WooCommerce Store API, kono password/secret lage na).
* Login, Orders, Checkout/Payment, Seller Dashboard, Chat: app er bhitore website (WebView). Customer login thake, payment gateway (bKash/COD etc.) website er moto-i kaj kore. Header/footer lukano thake jate app er moto lage.
* Colors site er sathe mile: Navy `#0B1F45`, price `#172554`, old price `#94A3B8`, sale badge `#b61438`, Add to bag `#0e1428`.

## Step 1 – WordPress e bridge plugin update (1 minute)

1. WordPress Admin → Plugins → Add New → Upload Plugin → `wordpress/fashion-adda-mobile-api.zip` (v1.4.1). Purano 1.0.0 thakle replace korun, tarpor Activate.
2. Browser e kholen: `https://fashionaddabd.com/wp-json/fashion-adda-mobile/v1/config` – JSON ashle thik.
3. Cache plugin (LiteSpeed/WP Rocket/Cloudflare) e **ei path gulo cache theke bad din**: `/wp-json/wc/store/` ar `?fa_app_cart=`. Na dile cart e golmal hote pare.

v1.2.0 theke app product-options endpoint diye marketplace-er `_fabm_colors` / `_fabm_sizes` data ney; selected Color/Size Store API cart item metadata-te save hoy ebong checkout/order-e pathano hoy. Plugin theke app paay: home banner (WP admin er slider setting), page link, phone/WhatsApp, logo, ar "app cart → website checkout" hand-off.
Plugin na dileo catalog/cart kaj kore, kintu banner/Checkout hand-off kaj korbe na.

## Step 2 – APK banano (kono software install lage na)

1. https://github.com e free account → **New repository** (Private rakhte paren).
2. Ei folder er **sob file** (`.github` folder shoho) repository te upload korun (Add file → Upload files). `.github` hidden folder hole drag-drop korun.
3. Repository → **Actions** tab → "Build Android APK" → **Run workflow**.
4. 8–15 minute por job sobuj hole, job er niche **Artifacts → fashion-adda-apk** download korun. Vitore `fashion-adda.apk`.
5. Phone e APK pathan → khulun → "Install unknown apps" allow korun → Install.

### Nijer computer e banate chaile
```bash
flutter create --platforms=android --org com.fashionaddabd --project-name fashion_adda .
# AndroidManifest.xml e <uses-permission android:name="android.permission.INTERNET"/> add korun
cp -r android_overrides/res/. android/app/src/main/res/
flutter pub get
flutter build apk --release
```
APK: `build/app/outputs/flutter-apk/app-release.apk`

## Ei update e ki ki thik kora hoyeche (plugin v1.2.1 / app v1.0.1)
* **Home/Shop list theke "Add to cart"**: Color/Size thaka product ager moto Size/Color chhara bag e dhukto. Ekhon app age option check kore, thakle product page e niye jay. Plugin-o app theke Size/Color chhara add hote dey na (website-er onno client-er behaviour bodlay ni).
* **Checkout hand-off**: Color/Size ekhon product-er asol saved option-er sathe milie neya hoy (ar Color-er chhobi-o cart e thake). Cart item label tolerant kora hoyeche.
* **Color swatch**: 3-digit hex (#fff) thik color dekhay; Color bachle gallery prothom chhobi te ashe.
* **Language switch**: ager moto poro app reset hoye Home e fire jay na, tab/cart thik thake.
* **Bangla**: Color / Size / Select / error message translate kora.
* **Plugin**: unpublished product-er options public hoy na; WooCommerce na thakle fatal error hoy na.
* `pubspec.yaml` Dart `>=3.4.0` (PopScope-er jonno).

## v1.2.2 / app v1.0.2
* **Category image**: plugin e notun `/categories` endpoint. Category-r nijer image na thakle oi category-r ekta product-er chhobi dekhay; tao na thakle category-r prothom okkhor. (Plugin update na korle ager moto kaj kore, kintu image nao ashte pare.)
* **Home chat icon**: Home-er upore (language toggle-er pashe) chat icon, tap korle website-er chat page khole.

## app v1.0.3
* **Home chat button**: website-er moto purple chat bubble Home-er niche ডান pashe (Messages tab khole).
* **Messages tab**: ager moto order page e jay na. Plugin chat page na dile site home khule website-er chat bubble / Messages button nijei chape.

## plugin v1.2.3 / app v1.0.4
* **"Please select color/size" error**: website-er marketplace plugin Size/Color form field theke pore, app JSON pathay. Plugin ekhon app-er validated Color/Size ta form field-e boshiye dey. Error message-e ekhon "received: ..." dekhay (server ki pelo).

## app v1.0.5 (speed)
* App khulleই Home age-er data (banner, category, product) diye sathe sathe dekhay, pichone notun data load hoy.
* Chhobi screen-er size onujayi decode hoy (kom memory, drut scroll).
* Product page-e Store API ar options ekshathe load hoy; variation select-e extra request nei.
* Home-e duplicate config request bondho; internet na thakle purano data thake.

## app v1.1.0 (UI upgrade)
* **Skeleton loading**: Home, Shop, Wishlist-e spinner-er bodole pulse placeholder.
* **Wishlist**: product card ar product page-e heart; Account → My Wishlist.
* **Recently Viewed** (Home) ar **You May Also Like** (product page).
* **Product page**: thumbnail strip, chhobi tap korle zoom, link copy, delivery/support strip.
* **Product card**: rating, stock overlay, soft shadow.
* **Cart**: free delivery progress bar (WordPress theme-er "free ship over" amount theke).
* **Shop**: kotogulo product ache dekhay.

## plugin v1.2.4 / app v1.1.1 (Size / Color)
* Plugin Size/Color data array, JSON ba comma-separated, jei format-e thak, porte pare. Endpoint cache hoy na (CDN purano khali jawab dey na).
* App options-er last known copy rakhe; request fail korle seta dekhay.
* Check link: `https://fashionaddabd.com/wp-json/fashion-adda-mobile/v1/product-options/PRODUCT_ID?debug=1`

## plugin v1.3.0 / app v1.2.0
* **Messages tab**: website-er chat box open kore shudhu chat box-i full screen e dekhay (upore home/banner/bubble thake na).
* Home-er floating chat bubble ar upore chat icon soriye deya hoyeche. Onno page-e website-er floating bubble lukano hoy.
* **Marketplace links**: website-er main menu (Hot Deals, Flash Sell, Our Sellers ...) app-er Home e quick chip, ar Account → Marketplace e.
* Hot Deals app-er native sale list e khole (drut).

## app v1.2.1 (Messages)
* Messages tab ar website-er "Messages" link follow kore na (oi link Dashboard e niye jay). Age purple chat bubble-e chape, tarpor chat box full screen kore.
* Account/Dashboard page-e navigate hole app seta atkay.
* Chat box na pele WhatsApp / Call / Try again dekhay, ar niche chhoto debug lekha (bubble-er class-er nam) thake.

## plugin v1.4.0 / app v1.3.0 — AI chat (Messages)
Messages ট্যাবে চাপলে এখন অ্যাপের নিজস্ব চ্যাট স্ক্রিন খোলে; কাস্টমার প্রশ্ন করলে AI উত্তর দেয় (পণ্য খোঁজা, দাম/স্টক, অর্ডার স্ট্যাটাস)।
**চালু করার ধাপ:** WordPress → Settings → *Fashion Adda App AI* → Anthropic API key বসান (console.anthropic.com থেকে), ডেলিভারি/রিটার্ন/পেমেন্টের তথ্য "Extra nirdesh" বক্সে লিখুন → Save।
Key শুধু সার্ভারে থাকে। দৈনিক মেসেজ লিমিট দেওয়া আছে (ডিফল্ট ৫০০)। Key না থাকলে অ্যাপ WhatsApp / কলের অপশন দেখায়।

## plugin v1.4.1 / app v1.3.1 — Marketplace AI (Gemini / ChatGPT) diye chat
App-er Messages chat ekhon apnar **Marketplace → AI Assistant**-e deya Gemini / ChatGPT key-i bebohar kore (website-er support chat-er moto same step, same safety rule, same "Sait-er atirikto tothyo" box).
* Product khuje card dekhay, delivery charge/payment/category tothyo marketplace setting theke ney.
* Order status: customer logged in noy, tai order number **ar** oi order-er phone number mile gele tobei dekhay.
* AI na parle app WhatsApp / Call button dekhay; prosno ta Settings → Fashion Adda App AI-te "je prosner uttor dite parenni" list-e jomay.
* Marketplace AI chalu na thakle (ba key na thakle) tobe-i Settings → Fashion Adda App AI-er Anthropic key backup hishebe kaj kore.

## Domain / URL change
`lib/config.dart` → `baseUrl`.

## Google Play Store e dite chaile
Ei APK debug key diye sign kora (phone e install er jonno thik). Play Store er jonno nijer **keystore** diye sign kora `.aab` lagbe, Play Console developer account ($25 ekbar), Privacy Policy URL, screenshots. Icon: `store/icon-512.png`.

## Ekhono jeta jana dorkar (sotti kotha)
* Ei workspace e Flutter/Android SDK chhilo na, tai **code compile kore APK banano hoyni, phone/emulator e test-o hoyni**. Code ta static check kora (bracket, import), kintu proothom GitHub build e chhoto compile error ashte pare. Error ashle Actions er red step er log copy kore pathan, thik kore dibo.
* Live site e Store API ar plugin endpoint test kora jayni. Product Color/Size, variation, cart, checkout ebong order live site-e test korte hobe. Flutter SDK ei workspace-e nei, tai APK build/compile kora hoyni.
* Push notification, Google/Facebook login, in-app chat (native), seller product upload (native) nei. Eigulo website er page diye WebView te cholbe.
