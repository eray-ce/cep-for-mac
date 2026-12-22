<p align="center">
  <img src="assets/cep-logo.svg" width="118" height="118" alt="CEp for Mac Logo" />
</p>

<h1 align="center">CEp for Mac</h1>

<p align="center">
  <strong>Hafif, %100 yerel, Swift/SwiftUI native macOS pano yöneticisi — Köşeden açılan Dock barı, büyüyen 2 sütunlu Pinler, Quicklinks ve Snippets.</strong><br/>
  <em>Lightweight, 100% local, native SwiftUI clipboard manager for macOS — Hot-corner Dock bar, expanding 2-column Pins, Quicklinks &amp; Snippets.</em>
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

### 3 Sütunlu Tam Pencere (`⌃I` — Değiştirilebilir)

Klasik pano yöneticilerinde pinlenen öğeler listenin en üstünde birikip son kopyalananları aşağı iter. **CEp for Mac**, pinler, görseller ve yazıları birbirinden net şekilde ayırır:

* **1. Sütun — Pinler (2 sütunlu ızgara):** Sabit metinler, görseller ve Quicklink'ler (`⌘1`–`⌘9` veya özel global kısayollarla).
* **2. Sütun — Son Kopyalananlar:** Üstte kutucuk ızgara halinde **Görseller** (ekran görüntüleri), altta temiz **Yazılar**.
* **3. Sütun — Geniş Canlı Önizleme:** Büyük görsel/metin önizlemesi, kaynak uygulama, piksel/karakter ve tarih bilgisi.

<p align="center">
  <img src="assets/screenshot-main.jpg" alt="CEp for Mac — 3 Sütunlu Ana Pencere" width="100%" />
</p>

### Öne Çıkan Özellikler

* **Odak Çalmayan Tasarım & Direkt Yapıştırma:** Pencere açıldığında arkadaki uygulaman odak kaybetmez; çift tıkla veya `Enter` ile doğrudan imlecin olduğu yere yapıştırır.
* **Değiştirilebilir Ana Kısayol:** Varsayılan `⌃I` kısayolunu **Ayarlar (`⚙`)** menüsünden istediğin tuş kombinasyonuyla (ör. `⌥V`, `⇧⌘V`) değiştirebilirsin.
* **Pinlere Özel Global Kısayollar:** İstediğin pine özel başlık ve global kısayol (ör. `⌥⇧1`) ata; uygulama kapalıyken bile bastığın anda yapıştırsın veya Quicklink'i açsın.
* **Quicklinks & Snippets (`;kısaltma`):** Web adresleri ve yerel klasörler için tek tık Quicklink ekle; `;mail`, `;iban` gibi kısaltmalarla herhangi bir uygulamada otomatik metin genişlet (`{tarih}` ve `{saat}` destekli).
* **%100 Yerel & Hafif:** Electron yok, bulut yok, telemetri yok. Saf Swift/SwiftUI + yerel SQLite (`~/Library/Application Support/CEpim/`). 300 pinlenmemiş öğe limiti (pinler asla silinmez), şifre yöneticisi koruması.

### Kısayollar

| Kısayol / Hareket | İşlev |
| :--- | :--- |
| **`⌃I`** *(Ayarlardan değiştirilebilir)* | 3 sütunlu ana pencereyi aç / kapat |
| **Fare → Seçili Köşe** *(Sol Alt / Sağ Alt / Sol Üst / Sağ Üst)* | İnce Dock barı + büyüyen 2 sütunlu Pinler kutusunu aç |
| **Çift Tık / `Enter`** | İmlecin olduğu yere doğrudan yapıştır *(Quicklink ise aç)* |
| **Sürükle-Bırak** | Barı otomatik gizleyerek görseli (PNG) veya yazıyı başka uygulamaya bırak |
| **`⌘C`** | Yalnızca panoya kopyala |
| **`⌘1` – `⌘9`** | Panel açıkken ilk 9 pini anında çalıştır |
| **Özel Global Kısayol** | Panel kapalıyken bile ilgili pini yapıştır / Quicklink'i aç |
| **`Tab` / `↑` `↓` / `Esc`** | Sütun ve öğeler arasında klavye gezintisi / Kapat |

### Kurulum

#### Seçenek 1: Hazır Uygulamayı İndir (Önerilen)
1. **[Releases](../../releases)** bölümünden son `CEp-for-Mac-v1.1.0.zip` paketini indirip aç.
2. `CEpim.app` uygulamasını **Uygulamalar (`/Applications`)** klasörüne sürükle.
3. İlk açılışta **Sağ Tık → Aç** yap (veya *Sistem Ayarları → Gizlilik ve Güvenlik → Yine de Aç*).
4. Otomatik yapıştırma ve Snippets için uygulama içindeki **İzin Gerekli** butonundan *Erişilebilirlik (Accessibility)* iznini ver.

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

### 3-Column Floating Main Window (`⌃I` — Customizable)

In traditional clipboard managers, pinned items pile up at the top and bury your most recent copies. **CEp for Mac** separates Pins, Images, and Text cleanly into dedicated zones:

* **Column 1 — Pins (2-column grid):** Permanent text snippets, pinned images, and Quicklinks with `⌘1`–`⌘9` or custom global shortcuts.
* **Column 2 — Recent History:** Compact square thumbnail grid for **Images/Screenshots** on top, clean scrollable **Text & Links** below.
* **Column 3 — Wide Live Preview:** Crisp full-size preview with source app, pixel/character metrics, timestamp, and quick actions.

<p align="center">
  <img src="assets/screenshot-main.jpg" alt="CEp for Mac — 3-Column Floating Main Window" width="100%" />
</p>

### Key Features

* **Non-Activating & Instant Direct Paste:** Opening CEp never steals focus from your active app — double-click or press `Enter` to paste straight into your blinking cursor.
* **Customizable Main Shortcut:** Change the default `⌃I` shortcut anytime in **Settings (`⚙`)** to any combo you prefer (e.g., `⌥V`, `⇧⌘V`).
* **Per-Pin Global Shortcuts:** Assign custom titles and global hotkeys (e.g., `⌥⇧1`) to any pinned item to paste text/images or launch Quicklinks even while CEp is closed.
* **Quicklinks & Snippets (`;keyword`):** Add 1-click URL or local folder Quicklinks, and expand text abbreviations like `;mail` or `;iban` in any app (supports `{tarih}` and `{saat}` placeholders).
* **100% Local & Ultra-Lightweight:** Pure Swift/SwiftUI + local SQLite (`~/Library/Application Support/CEpim/`). No Electron, no cloud, no telemetry. 300-item auto-pruning limit for unpinned history (pins are never deleted), plus automatic password manager exclusion.

### Shortcuts

| Shortcut / Gesture | Action |
| :--- | :--- |
| **`⌃I`** *(Customizable in Settings)* | Toggle the 3-column main window |
| **Mouse → Hot Corner** *(4 corners configurable)* | Open the quick Dock bar + expanding 2-column Pins box |
| **Double-Click / `Enter`** | Paste directly at cursor *(or open Quicklink)* |
| **Drag & Drop** | Auto-hides bar while dragging PNG images or text into any app |
| **`⌘C`** | Copy to clipboard only |
| **`⌘1` – `⌘9`** | Trigger top 9 pins while panel is open |
| **Custom Global Hotkey** | Directly paste pin / open Quicklink even when panel is closed |
| **`Tab` / `↑` `↓` / `Esc`** | Navigate columns & items / Close |

### Installation

#### Option 1: Download Prebuilt App (Recommended)
1. Download the latest `CEp-for-Mac-v1.1.0.zip` from **[Releases](../../releases)** and unzip it.
2. Drag `CEpim.app` into your **`/Applications`** folder.
3. On first launch, **Right-Click → Open** (or allow via *System Settings → Privacy & Security*).
4. Click the status pill inside the app to grant **Accessibility** permission for auto-paste and Snippets.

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

* All clipboard history, screenshots, pins, and snippets are stored strictly locally in `~/Library/Application Support/CEpim/`.
* Zero network calls, zero analytics, automatic exclusion for 1Password, Bitwarden, Apple Passwords, Keychain, and `ConcealedType` / `TransientType` pasteboard entries.
* Released under the [MIT License](LICENSE).
