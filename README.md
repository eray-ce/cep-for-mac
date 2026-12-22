<p align="center">
  <img src="assets/cep-logo.svg" width="118" height="118" alt="CEp for Mac Logo" />
</p>

<h1 align="center">CEp for Mac</h1>

<p align="center">
  <strong>Hafif, %100 yerel, Swift/SwiftUI native macOS pano yöneticisi, hızlı Dock barı, Quicklinks ve Snippets aracı.</strong><br/>
  <em>Lightweight, 100% local, native SwiftUI clipboard manager for macOS with a 3-column layout, bottom Dock bar, expanding Pins, Quicklinks, and Snippets.</em>
</p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/macOS-14.0%2B%20(Apple%20Silicon)-3B82F6?style=flat-square" />
  <img alt="Swift" src="https://img.shields.io/badge/Swift-Native%20AppKit%20%2B%20SwiftUI-1E3A5F?style=flat-square" />
  <img alt="Privacy" src="https://img.shields.io/badge/Privacy-100%25%20Local%20SQLite-10B981?style=flat-square" />
  <img alt="License" src="https://img.shields.io/badge/License-MIT-64748B?style=flat-square" />
</p>

---

## Neden CEp for Mac?

Klasik pano yöneticilerinde pinlenen öğeler listenin en üstünde birikip son kopyalananları aşağı iter. **CEp for Mac**, pinler, görseller ve yazıları birbirinden net şekilde ayırır:

* **3 Sütunlu Ana Pencere (`⌃I`):**
  * **1. Sütun — Pinler (2 sütunlu ızgara):** Sabit metinler, görseller ve Quicklink'ler.
  * **2. Sütun — Son Kopyalananlar:** Üstte kutucuk ızgara halinde **Görseller** (ekran görüntüleri), altta temiz **Yazılar**.
  * **3. Sütun — Geniş Önizleme:** Canlı büyük görsel/metin önizlemesi, kaynak uygulama, boyut ve tarih bilgisi.
* **Alt Dock Barı & Büyüyen Pinler Kutusu (Sol Alt Köşe):**
  * Fareyi ekranın sol alt köşesine götürdüğünde altta Apple Dock boyutunda yatay kart barı açılır; sağdaki ayrı **Pinler** kutusunun üzerine gelindiğinde yukarı doğru 2 sütun halinde büyür.
  * Fare üzerinden çekilince kendiliğinden gizlenir.
  * Bir kartı **sürüklemeye başladığın anda** bar görünmez ve tıklama-geçirgen olur; ekranın altındaki sohbet veya uygulama alanlarına rahatça bırakabilirsin.
* **Odak Çalmayan Tasarım & Direkt Yapıştırma:**
  * Panel açıldığında arkadaki uygulaman odak kaybetmez; çift tıkla veya `Enter` ile doğrudan imlecin olduğu yere yapıştırır.
* **Pinlere Özel Global Kısayollar:**
  * İstediğin pine özel başlık ve global kısayol (ör. `⌥⇧1`) ata; uygulama kapalıyken bile bastığın anda yapıştırsın veya Quicklink'i açsın.
* **Quicklinks & Snippets (`;kısaltma`):**
  * Web adresleri veya yerel klasörler için tek tık Quicklink ekle.
  * `;mail`, `;iban` gibi kısaltmalarla herhangi bir uygulamada otomatik metin genişlet (`{tarih}` ve `{saat}` destekli).
* **%100 Yerel & Hafif:**
  * Electron yok, bulut yok, telemetri yok. Saf Swift/SwiftUI + yerel SQLite (`~/Library/Application Support/CEpim/`).
  * 300 pinlenmemiş öğe limiti (pinler asla silinmez), şifre yöneticilerini otomatik yoksayma.

---

## Kısayollar

| Kısayol / Hareket | İşlev |
| :--- | :--- |
| **`⌃I`** | 3 sütunlu ana pencereyi aç / kapat |
| **Fare → Sol Alt Köşe** | Alt yatay Dock barı + sağda büyüyen Pinler kutusunu aç |
| **Çift Tık / `Enter`** | İmlecin olduğu yere doğrudan yapıştır *(Quicklink ise aç)* |
| **Sürükle-Bırak** | Görseli (PNG) veya yazıyı doğrudan başka uygulamaya bırak |
| **`⌘C`** | Yalnızca panoya kopyala |
| **`⌘1` – `⌘9`** | Panel açıkken ilk 9 pini anında çalıştır |
| **Özel Global Kısayol** | Panel kapalıyken bile ilgili pini yapıştır / Quicklink'i aç |
| **`Tab` / `↑` `↓` / `Esc`** | Sütun ve öğeler arasında klavye gezintisi / Kapat |

---

## Kurulum

### Seçenek 1: Hazır Uygulamayı İndir (Önerilen)
1. Sağ taraftaki **[Releases](../../releases)** bölümünden son `CEp-for-Mac-v1.0.0.zip` paketini indirip aç.
2. `CEpim.app` uygulamasını **Uygulamalar (`/Applications`)** klasörüne sürükle.
3. İlk açılışta macOS imzasız uygulama uyarısı verirse uygulamaya **Sağ Tık → Aç** yap (veya *Sistem Ayarları → Gizlilik ve Güvenlik → Yine de Aç*).
4. Otomatik yapıştırma ve Snippets için uygulama içindeki **İzin Gerekli** butonundan *Erişilebilirlik (Accessibility)* iznini ver.

### Seçenek 2: Kaynak Koddan Derle (Xcode Gerekmez)
Yalnızca Apple Command Line Tools (`swiftc`) yeterlidir:

```zsh
git clone https://github.com/erayceskin/cep-for-mac.git
cd cep-for-mac
./scripts/build_app.sh release
open build/CEpim.app
```

---

## Gizlilik & Güvenlik

* Tüm pano geçmişi, görseller, pinler ve snippet'lar yalnızca cihazında `~/Library/Application Support/CEpim/` altında tutulur.
* Uygulama hiçbir harici sunucuya bağlanmaz; internet erişimi veya hesap gerektirmez.
* 1Password, Bitwarden, Apple Passwords, Keychain ve `ConcealedType` / `TransientType` etiketli hassas veriler otomatik olarak yoksayılır.

## Lisans

[MIT](LICENSE)
