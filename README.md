<p align="center">
  <img src="assets/cep-logo.svg" width="118" height="118" alt="CEp for Mac Logo" />
</p>

<h1 align="center">CEp for Mac</h1>

<p align="center">
  <strong>Hafif, %100 yerel, Swift/SwiftUI native macOS pano yöneticisi — Köşeden açılan Dock barı, Uygulama Yağmuru, Anlık Çeviri, Quicklinks ve Snippets.</strong><br/>
  <em>Lightweight, 100% local, native SwiftUI clipboard manager for macOS — Hot-corner Dock bar, App Rain Launcher, Instant Hover Translate, Quicklinks &amp; Snippets.</em>
</p>

<p align="center">
  <a href="#türkçe">🇹🇷 Türkçe</a> • <a href="#english">🇬🇧 English</a>
</p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/macOS-14.0%2B%20(Apple%20Silicon)-3B82F6?style=flat-square" />
  <img alt="Swift" src="https://img.shields.io/badge/Swift-Native%20AppKit%20%2B%20SwiftUI-1E3A5F?style=flat-square" />
  <img alt="Privacy" src="https://img.shields.io/badge/Privacy-100%25%20Local%20SQLite-10B981?style=flat-square" />
  <img alt="License" src="https://img.shields.io/badge/License-MIT-64748B?style=flat-square" />
</p>

---

<a id="türkçe"></a>
## 🇹🇷 Türkçe

### Köşeden Açılan Hızlı Dock Barı + Büyüyen Pinler Kutusu

CEp for Mac'in en öne çıkan özelliği: **Fareyi seçtiğin ekran köşesine (varsayılan: Sol Alt) götürdüğünde**, Apple Dock boyutunda ince, karanlık buzlu cam bir yatay pano barı anında açılır; hemen yanındaki ayrı **Pinler** kutusu üzerine geldiğinde **2 sütun halinde büyüyerek** geniş alanda seçim yapmanı sağlar.

* **4 Köşe Desteği (Ayarlar → ⚙):** Apple Dock'unu sağda, solda veya altta kullanman fark etmez — **Sol Alt**, **Sağ Alt**, **Sol Üst** veya **Sağ Üst** köşeden birini seçebilir (veya kapatabilirsin). Üst köşeler üst kenardan, alt köşeler alt kenardan açılır.
* **Fare Çekilince Otomatik Gizlenme:** İşin bitip fareyi çektiğinde bar kendiliğinden kaybolur.
* **Sürüklerken Tıklama-Geçirgen Gizlenme:** Herhangi bir görseli veya yazıyı sürüklemeye başladığın anda bar görünmez olur; altındaki sohbet kutusuna, tarayıcıya veya tasarım uygulamasına rahatça bırakabilirsin.

<p align="center">
  <img src="assets/screenshot-dock.jpg" alt="CEp for Mac — Köşeden Açılan Dock Barı ve Büyüyen Pinler Kutusu" width="100%" />
</p>

### Uygulama Yağmuru Başlatıcı (`⌘Space` — Değiştirilebilir)

**CEp for Mac** artık 2'si 1 arada: hem pano yöneticisi hem de hafif bir uygulama başlatıcı. **`⌘Space`** tuşuna bastığında ekranın tam üst ortasından, yüksekliğin **1/3'ü** boyutunda karanlık buz mavisi bir cam panel yumuşakça aşağı kayar:

* **Arama Boşken (Uygulama Yağmuru):** Mac'indeki uygulama ikonları sakin bir yağmur gibi yukarıdan aşağı süzülür; üzerine geldiğinde büyüyüp adı görünür, tıkladığın anda açılır.
* **Harf Yazdıkça (Havada Asılı Kartlar):** Türkçe karakter duyarlı fuzzy arama (`"wh"` → `WhatsApp`, `"saf"` → `Safari`) ve sık kullanılanları öne alma (frecency) ile eşleşen uygulamalar havada asılı kartlara dönüşür.
* **Hızlı Kontroller:** `Enter` ile en ilgili (1. sıra) uygulamayı aç, `←`/`→` ile seç, `⌘↵` ile Finder'da göster, `Esc` ile yukarı kaydırarak kapat. (`Safari` dahil Cryptex sistem uygulamalarını da indeksler.)

> **Önemli (`⌘Space` ve Spotlight):** `⌘Space` kısayolunun doğrudan CEp Başlatıcı'yı açması için **Sistem Ayarları → Klavye → Klavye Kısayolları → Spotlight** bölümünden *"Spotlight aramasını göster (`⌘Space`)"* seçeneğini kapatabilir veya farklı bir tuşa alabilirsin. Dilersen CEp içindeki **Ayarlar (`⚙`)** menüsünden başlatıcı kısayolunu istediğin kombinasyonla da değiştirebilirsin.

<p align="center">
  <img src="assets/screenshot-launcher.jpg" alt="CEp for Mac — Uygulama Yağmuru Başlatıcı" width="100%" />
</p>

### Anlık Hover Çeviri (`⌥ + ⌘` — 220 ms basılı tut)

Ekran görüntüsü kısayollarıyla (`⌘⇧3/4/5`) çakışmaması için varsayılan tetikleyici **`Option + Command` (`⌥ + ⌘`)** olarak ayarlanmıştır (Ayarlar'dan `⌥ + ⇧` veya `⌃ + ⇧` seçebilirsin). Herhangi bir kelimenin veya cümlenin üzerinde tuşları **220 ms** basılı tuttuğunda imlecin üstünde, kelimeyi kapatmayan hafif saydam buz mavisi cam bir baloncuk açılır:

* **Akıllı Karma Çıktı:** Hem seçili kelimenin anlamını hem de bulunduğu cümlenin çevirisini tek bakışta sade bir düzende gösterir.
* **Canlı Kontroller:** Tuşları basılı tutmaya devam ederken baloncuktaki **`EN ⇄ TR`** (`Tab`) butonuyla yön değiştirebilir veya **`Kopyala`** (`C`) ile çeviriyi panoya alabilirsin.
* **Hibrit Okuma (AX + Vision OCR):** Native uygulamalarda *Accessibility (`AX`)* ile anında metin okur; tarayıcı, PDF ve görsellerde isteğe bağlı *Apple Vision OCR* devreye girer (Ekran Kaydı izni gerekir).
* **3 Sağlayıcılı Yedekli Motor:** Ücretsiz ve hızlı 3 çeviri sağlayıcısı ile HTTP 429 hız sınırlarına dayanıklı, önbellekli çeviri.

### 3 Sütunlu Tam Pencere (`⌘P` — Değiştirilebilir)

Klasik pano yöneticilerinde pinlenen öğeler listenin en üstünde birikip son kopyalananları aşağı iter. **CEp for Mac**, pinler, görseller ve yazıları birbirinden net şekilde ayırır:

* **1. Sütun — Pinler (2 sütunlu ızgara):** Sabit metinler, görseller ve Quicklink'ler (`⌘1`–`⌘9` veya özel global kısayollarla).
* **2. Sütun — Son Kopyalananlar:** Üstte kutucuk ızgara halinde **Görseller** (ekran görüntüleri), altta temiz **Yazılar**.
* **3. Sütun — Geniş Canlı Önizleme:** Büyük görsel/metin önizlemesi, kaynak uygulama, piksel/karakter ve tarih bilgisi.

<p align="center">
  <img src="assets/screenshot-main.jpg" alt="CEp for Mac — 3 Sütunlu Ana Pencere" width="100%" />
</p>

### Öne Çıkan Özellikler

* **Odak Çalmayan Tasarım & Direkt Yapıştırma:** Pencere açıldığında arkadaki uygulaman odak kaybetmez; çift tıkla veya `Enter` ile doğrudan imlecin olduğu yere yapıştırır.
* **Değiştirilebilir Ana Kısayollar:** Varsayılan pano (`⌘P`) ve **Uygulama Yağmuru Başlatıcı (`⌘Space`)** kısayollarını **Ayarlar (`⚙`)** menüsünden istediğin tuş kombinasyonuyla değiştirebilirsin.
* **Pinlere Özel Global Kısayollar:** İstediğin pine özel başlık ve global kısayol (ör. `⌥⇧1`) ata; uygulama kapalıyken bile bastığın anda yapıştırsın veya Quicklink'i açsın.
* **Quicklinks & Snippets (`;kısaltma`):** Web adresleri ve yerel klasörler için tek tık Quicklink ekle; `;mail`, `;iban` gibi kısaltmalarla herhangi bir uygulamada otomatik metin genişlet (`{tarih}` ve `{saat}` destekli).
* **%100 Yerel Pano & Pil Dostu Olay Tabanlı Mimari:** Electron yok, bulut yok, telemetri yok. Saf Swift/SwiftUI + yerel SQLite (`~/Library/Application Support/CEpim/`). Sıcak köşe algılama ve izin kontrolleri tamamen olay tabanlıdır (boşta sıfır polling, ekran uykusunda duraklama). 300 pinlenmemiş öğe limiti (pinler asla silinmez), şifre yöneticisi koruması.

### Kısayollar

| Kısayol / Hareket | İşlev |
| :--- | :--- |
| **`⌘P`** *(Ayarlardan değiştirilebilir)* | 3 sütunlu pano penceresini aç / kapat |
| **`⌘Space`** *(Ayarlardan değiştirilebilir)* | Uygulama Yağmuru Başlatıcıyı aç / kapat |
| **`⌥ + ⌘`** *(220 ms basılı tut)* | Fare altındaki kelime ve cümleyi anlık çevir (`Tab`: EN⇄TR, `C`: Kopyala) |
| **Fare → Seçili Köşe** *(Sol Alt / Sağ Alt / Sol Üst / Sağ Üst)* | İnce Dock barı + büyüyen 2 sütunlu Pinler kutusunu aç |
| **Çift Tık / `Enter`** | İmlecin olduğu yere doğrudan yapıştır *(Quicklink ise aç)* |
| **Sürükle-Bırak** | Barı otomatik gizleyerek görseli (PNG) veya yazıyı başka uygulamaya bırak |
| **`⌘C`** | Yalnızca panoya kopyala |
| **`⌘1` – `⌘9`** | Panel açıkken ilk 9 pini anında çalıştır |
| **Özel Global Kısayol** | Panel kapalıyken bile ilgili pini yapıştır / Quicklink'i aç |
| **`Tab` / `↑` `↓` / `Esc`** | Sütun ve öğeler arasında klavye gezintisi / Kapat |

### Kurulum

#### Seçenek 1: Hazır Uygulamayı İndir (Önerilen)
1. **[Releases](../../releases)** bölümünden son `CEp-for-Mac-v1.3.0.zip` paketini indirip aç.
2. `CEpim.app` uygulamasını **Uygulamalar (`/Applications`)** klasörüne sürükle.
3. İlk açılışta **Sağ Tık → Aç** yap (veya *Sistem Ayarları → Gizlilik ve Güvenlik → Yine de Aç*).
4. Otomatik yapıştırma ve Snippets için uygulama içindeki **İzin Gerekli** butonundan *Erişilebilirlik (Accessibility)* iznini ver.
5. `⌘Space` için Spotlight çakışmasını kaldırmak adına *Sistem Ayarları → Klavye → Klavye Kısayolları → Spotlight* içinden *"Spotlight aramasını göster"* kutusunu kapat.

> **İmzasız Uygulama & macOS Erişilebilirlik Uyarısı Hakkında:** CEp for Mac açık kaynaklıdır ve ücretli Apple Developer sertifikasıyla imzalanmamıştır (notarized değildir). Bu nedenle macOS ilk açılışta Gatekeeper uyarısı gösterebilir ve *Erişilebilirlik* izni verirken standart **"Mac'iniz verilerinizi bu uygulamadan koruyamaz"** kalkan uyarısını açabilir. Bu uyarı, klavye kontrolü izni alan tüm uygulamalar için macOS tarafından genel olarak gösterilir; CEpim **hiçbir ağ çağrısı yapmaz**, Mesajlar/Fotoğraflar gibi verilere erişmez ve Erişilebilirlik iznini yalnızca **çift tıkla `⌘V` yapıştırma** ile **`;kısaltma` Snippets** için kullanır. İstersen tüm kaynak kodu bu depodan inceleyip kendi Mac'inde derleyebilirsin.

#### Seçenek 2: Kaynak Koddan Derle (Xcode Gerekmez)
Yalnızca Apple Command Line Tools (`swiftc`) yeterlidir:

```zsh
git clone https://github.com/eray-ce/cep-for-mac.git
cd cep-for-mac
./scripts/build_app.sh release public
open build/CEpim.app
```

---

<a id="english"></a>
## 🇬🇧 English

### Hot-Corner Quick Dock Bar + Expanding Pins Box

The standout feature of **CEp for Mac**: glide your cursor into your chosen screen corner (default: **Bottom-Left**) and a sleek, dark frosted-glass horizontal clipboard bar slides out at Apple Dock size. Hover over the companion **Pins** box next to it and it smoothly expands into a spacious **2-column grid** for effortless picking.

* **4-Corner Configuration (Settings → ⚙):** Whether you keep your macOS Dock on the bottom, left, or right, choose **Bottom-Left**, **Bottom-Right**, **Top-Left**, or **Top-Right** (or turn it off). Top corners slide down from the top edge; bottom corners slide up from the bottom edge.
* **Auto-Hide on Mouse Leave:** Move your pointer away and the bar smoothly glides out of sight.
* **Click-Through Auto-Hide While Dragging:** The instant you start dragging any image or text card, the bar fades out and becomes drop-through so you can drop directly onto chat inputs or apps underneath.

<p align="center">
  <img src="assets/screenshot-dock.jpg" alt="CEp for Mac — Hot-Corner Quick Dock Bar and Expanding Pins Box" width="100%" />
</p>

### App Rain Launcher (`⌘Space` — Customizable)

**CEp for Mac** is now a 2-in-1 clipboard manager and lightweight app launcher. Press **`⌘Space`** and a dark ice-blue frosted-glass panel (1/3 of screen height) smoothly slides down from the top center:

* **Empty Search (App Rain):** Installed app icons gently drift down like rain; hover to reveal the app name and click to launch immediately.
* **As You Type (Floating Cards):** Turkish-aware fuzzy search (`"wh"` → `WhatsApp`, `"saf"` → `Safari`) with frecency ranking transforms matching apps into suspended floating cards.
* **Instant Controls:** Press `Enter` to open the top match, `←`/`→` to pick, `⌘↵` to reveal in Finder, `Esc` to slide away. (Includes macOS Cryptex system apps such as `Safari`.)

> **Important (`⌘Space` & Spotlight):** To use `⌘Space` for CEp Launcher instead of Apple Spotlight, open **System Settings → Keyboard → Keyboard Shortcuts → Spotlight** and uncheck *"Show Spotlight search (`⌘Space`)"* — or pick any other shortcut inside **CEp Settings (`⚙`)**.

<p align="center">
  <img src="assets/screenshot-launcher.jpg" alt="CEp for Mac — App Rain Launcher" width="100%" />
</p>

### Instant Hover Translate (`⌥ + ⌘` — hold 220 ms)

Default trigger is **`Option + Command` (`⌥ + ⌘`)** to avoid conflicting with macOS screenshot shortcuts (`⌘⇧3/4/5`), customizable in Settings (`⌥ + ⇧` or `⌃ + ⇧`). Hold it over any word or sentence for **220 ms** and a translucent ice-blue frosted-glass bubble opens cleanly above your cursor without covering the hovered text:

* **Smart Hybrid Output:** Shows the bold word meaning together with the surrounding sentence translation in a compact, overflow-free bubble.
* **Live Controls While Holding:** Click **`EN ⇄ TR`** (or press `Tab`) to flip direction, or click **`Copy`** (or press `C`) to copy the translation.
* **Hybrid Capture (AX + Vision OCR):** Reads native app text instantaneously via Accessibility (`AX`), with optional *Apple Vision OCR* fallback for browsers, PDFs, and images (requires Screen Recording permission).
* **3-Provider Resilient Engine:** Fast free translation with automatic HTTP 429 cooldown fallback and in-memory caching.

### 3-Column Floating Main Window (`⌘P` — Customizable)

In traditional clipboard managers, pinned items pile up at the top and bury your most recent copies. **CEp for Mac** separates Pins, Images, and Text cleanly into dedicated zones:

* **Column 1 — Pins (2-column grid):** Permanent text snippets, pinned images, and Quicklinks with `⌘1`–`⌘9` or custom global shortcuts.
* **Column 2 — Recent History:** Compact square thumbnail grid for **Images/Screenshots** on top, clean scrollable **Text & Links** below.
* **Column 3 — Wide Live Preview:** Crisp full-size preview with source app, pixel/character metrics, timestamp, and quick actions.

<p align="center">
  <img src="assets/screenshot-main.jpg" alt="CEp for Mac — 3-Column Floating Main Window" width="100%" />
</p>

### Key Features

* **Non-Activating & Instant Direct Paste:** Opening CEp never steals focus from your active app — double-click or press `Enter` to paste straight into your blinking cursor.
* **Customizable Main Shortcuts:** Change both the default clipboard shortcut (`⌘P`) and the **App Rain Launcher (`⌘Space`)** shortcut anytime in **Settings (`⚙`)**.
* **Per-Pin Global Shortcuts:** Assign custom titles and global hotkeys (e.g., `⌥⇧1`) to any pinned item to paste text/images or launch Quicklinks even while CEp is closed.
* **Quicklinks & Snippets (`;keyword`):** Add 1-click URL or local folder Quicklinks, and expand text abbreviations like `;mail` or `;iban` in any app (supports `{tarih}` and `{saat}` placeholders).
* **Battery-Friendly Event-Driven Design:** Pure Swift/SwiftUI + local SQLite (`~/Library/Application Support/CEpim/`). Hot-corner detection and permission monitoring are fully event-driven with zero idle polling and automatic pause during display sleep. 300-item auto-pruning limit for unpinned history (pins are never deleted), plus automatic password manager exclusion.

### Shortcuts

| Shortcut / Gesture | Action |
| :--- | :--- |
| **`⌘P`** *(Customizable in Settings)* | Toggle the 3-column clipboard window |
| **`⌘Space`** *(Customizable in Settings)* | Toggle the App Rain Launcher |
| **`⌥ + ⌘`** *(Hold 220 ms)* | Instant hover translate under cursor (`Tab`: EN⇄TR, `C`: Copy) |
| **Mouse → Hot Corner** *(4 corners configurable)* | Open the quick Dock bar + expanding 2-column Pins box |
| **Double-Click / `Enter`** | Paste directly at cursor *(or open Quicklink)* |
| **Drag & Drop** | Auto-hides bar while dragging PNG images or text into any app |
| **`⌘C`** | Copy to clipboard only |
| **`⌘1` – `⌘9`** | Trigger top 9 pins while panel is open |
| **Custom Global Hotkey** | Directly paste pin / open Quicklink even when panel is closed |
| **`Tab` / `↑` `↓` / `Esc`** | Navigate columns & items / Close |

### Installation

#### Option 1: Download Prebuilt App (Recommended)
1. Download the latest `CEp-for-Mac-v1.3.0.zip` from **[Releases](../../releases)** and unzip it.
2. Drag `CEpim.app` into your **`/Applications`** folder.
3. On first launch, **Right-Click → Open** (or allow via *System Settings → Privacy & Security*).
4. Click the status pill inside the app to grant **Accessibility** permission for auto-paste and Snippets.
5. Disable the default Spotlight shortcut under *System Settings → Keyboard → Keyboard Shortcuts → Spotlight* if you want `⌘Space` dedicated to CEp Launcher.

> **Unsigned App & macOS Accessibility Warning:** CEp for Mac is open-source and not signed/notarized with a paid Apple Developer certificate. As a result, macOS shows Gatekeeper on first launch and may display the standard *"Your Mac can't protect your data from this app"* warning when granting **Accessibility** permission. That warning is shown by macOS for apps requesting keyboard/accessibility control; CEp makes **zero network calls**, never accesses Messages or Photos, and uses Accessibility strictly for **double-click `⌘V` pasting** and **`;keyword` Snippets**. You can audit the entire source code or build it yourself locally anytime.

#### Option 2: Build from Source (No Xcode Required)
Only Apple Command Line Tools (`swiftc`) are required:

```zsh
git clone https://github.com/eray-ce/cep-for-mac.git
cd cep-for-mac
./scripts/build_app.sh release public
open build/CEpim.app
```

---

## Privacy & License

* All clipboard history, screenshots, pins, and snippets are stored strictly locally in `~/Library/Application Support/CEpim/` with zero analytics and zero cloud sync.
* **Network Disclosure:** The clipboard manager makes zero network calls. Only when you explicitly trigger **Instant Hover Translate (`⌥ + ⌘`)** is the hovered text sent to the translation endpoint (can be disabled anytime in Settings).
* Automatic exclusion for 1Password, Bitwarden, Apple Passwords, Keychain, and `ConcealedType` / `TransientType` pasteboard entries.
* Released under the [MIT License](LICENSE).
