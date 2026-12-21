<p align="center"><img src="Resources/AppIcon.png" width="160" alt="AppGrid simgesi"></p>

<h1 align="center">AppGrid</h1>
<p align="center"><b>1.3.0 “Lagoon”</b> · ebgdev · <a href="mailto:ebgdev@proton.me">ebgdev@proton.me</a> · MIT</p>

<p align="center">
  <a href="https://github.com/ebgdev/AppGrid/releases/latest"><img alt="Release" src="https://img.shields.io/github/v/release/ebgdev/AppGrid"></a>
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/license-MIT-blue"></a>
  <img alt="macOS 13+" src="https://img.shields.io/badge/macOS-13%2B-black">
  <a href="https://github.com/ebgdev/AppGrid/actions/workflows/build.yml"><img alt="Build" src="https://github.com/ebgdev/AppGrid/actions/workflows/build.yml/badge.svg"></a>
  <a href="https://github.com/sponsors/ebgdev"><img alt="Sponsor" src="https://img.shields.io/github/sponsors/ebgdev?label=Sponsor&logo=GitHub&color=ea4aaa"></a>
</p>

*[English](README.md)*

<p align="center"><img src="docs/hero.jpg" alt="Bir uygulama sayfası ve bir klasör gösteren AppGrid" width="100%"></p>

macOS için eski Launchpad tarzında tam ekran uygulama ızgarası: bulanık arka plan, sayfalı simge ızgarası, arama, klasörler ve trackpad'de sıkıştırarak açma.

Yeni macOS sürümleri Launchpad'in yerine Spotlight içinde, Spotlight dizinine bağlı bir Uygulamalar ekranı koydu. AppGrid uygulama klasörlerini doğrudan okur, dizinlemeyi beklemez.

Apple ile bağlantılı değildir ve Apple tarafından onaylanmamıştır. "Launchpad" ve "Spotlight" Apple'ın ticari markalarıdır ve burada yalnızca bu projenin neyin yerine geçtiğini anlatmak için geçer. Uygulama Apple'a ait görsel kullanmaz; görünen simgeler kurulu uygulamaların kendi simgeleridir.

## Özellikler

- **Sıkıştırarak açma**: başparmak + üç parmak (ya da beş parmak). Hareketi kimin karşılayacağını menü çubuğu simgesi → **Sıkıştırma Hareketi** altından seç: *Sadece AppGrid* (Apple'ınkini senin için kapatır), *İkisi birden* ya da *Sadece Apple*.
- **Kendi sıralaman**: simgeyi sürükleyerek taşı; sol ya da sağ kenarda tutarsan diğer sayfaya geçer. Sıra bundle ID ile kaydedilir, yeniden başlatmada korunur; yeni kurulan uygulamalar sona eklenir. **Sıralamayı Sıfırla** alfabetik sıraya döner.
- **Klasörler**: bir uygulamayı başka bir uygulamanın ortasına bırakınca klasör olur; bir klasörün üstüne bırakınca o klasöre eklenir. Tıklayarak aç, adına tıklayarak değiştir, içinde sürükleyerek sırala, panelin dışına sürükleyerek çıkar. Bir klasör tam bir sayfa uygulama alır (varsayılan 7 × 5 ızgarada 35).
- **Arama**: yazdıkça arar, klasörlerin içindekileri de bulur. Return ilk sonucu açar.
- **Esc**: açık klasörü kapatır, yoksa ızgarayı anında kapatır.
- **Ayarlar** (menü çubuğu simgesi → **Ayarlar…**): arka plan rengi ve koyuluğu, masaüstü bulanıklığı, klasör paneli rengi ve opaklığı, klasör açıkken arkadaki ızgaranın ne kadar bulanık ve karanlık olacağı, simge boyutu, sütun ve satır sayısı, uygulama adlarını gösterme, yazı rengi, girişte başlatma.
- **Yeni uygulamalar**, açılana kadar adının önünde mavi bir nokta taşır.
- **App Store uygulamalarını silme**: simgeler titreyene kadar bir simgeyi basılı tut, **×**'e tıkla ve onayla. Uygulama Çöp Sepeti'ne gider (Mac'in parolanı sorabilir). Esc ya da bir tıklama titremeyi durdurur.
- **Dock'ta göster**: ilk açılışta önerilir; sonra menü çubuğu simgesi → **Dock'ta Göster** (ya da Ayarlar → Genel) ile açılıp kapanır. AppGrid Dock'a senin için eklenir; tıklayınca ızgara açılır, Launchpad gibi.
- **Otomatik güncelleme** (ilk açılışta bir kez sorulur): yeni sürüm bu deponun Releases sayfasından indirilir, kontrol edilir ve arka planda kurulur; ızgarayı kapatınca AppGrid yeniden başlar.
- **Güncelleme denetimi**: yeni sürüm çıkınca menü çubuğu simgesinde mavi bir nokta (Dock simgesinde rozet) görünür, açılır pencere yok. Tek ağ isteği, bu deponun son sürümüne günde bir kez bakmaktır; Ayarlar'dan kapatılabilir.
- İşaretçinin olduğu ekranda ve en son baktığın sayfada açılır.
- Hızlı: pencere bir kez kurulur, simgeler açılışta arka planda hazırlanır, yalnızca görünen sayfa ve komşuları çizilir.
- Menü, sistem diline göre Türkçe ya da İngilizce.

## Kurulum — birini seç

### A) Hazır uygulama (hiçbir araç gerekmez)

1. **AppGrid-1.3.0.dmg** dosyasını [Releases](https://github.com/ebgdev/AppGrid/releases/latest) sayfasından indir, aç, **AppGrid**'i **Applications** klasörüne sürükle.
2. AppGrid'i Uygulamalar'dan aç. İlk seferde macOS geliştiriciyi doğrulayamadığını söyler: **Sistem Ayarları → Gizlilik ve Güvenlik**'i aç, aşağı kaydır ve **Yine de Aç**'a tıkla.
   (Ya da Terminal'de: `xattr -dr com.apple.quarantine /Applications/AppGrid.app`)
3. Menü çubuğunda ızgara simgesini gör. Bu kadar. 🎉

### B) Homebrew

```sh
brew install --cask ebgdev/tap/appgrid
```

Güncellemek için `brew upgrade --cask appgrid`, kaldırmak için `brew uninstall --cask appgrid`.

### C) Kaynaktan, tek komutla

```sh
git clone https://github.com/ebgdev/AppGrid.git && cd AppGrid && ./install.sh
```

Uygulamayı derler, `/Applications`'a kopyalar ve açar. Apple'ın Komut Satırı Araçları yoksa önce onların kurulumunu açar; bitince komutu yeniden çalıştır. Güncellemek için istediğin zaman tekrar çalıştırabilirsin.

AppGrid'i kaldırıp sıkıştırma hareketini macOS'a geri vermek için: `./uninstall.sh` (düzenini ve ayarlarını da silmek için `--forget` ekle).

### Geliştiriciler için

```sh
./build.sh                 # bu Mac için build/AppGrid.app
UNIVERSAL=1 ./build.sh     # Apple silicon + Intel
./make-dmg.sh              # dist/AppGrid-<sürüm>.dmg
```

Sürüm `Sources/AppGrid/AppInfo.swift` ve `Info.plist` içinde; ikisi farklıysa `build.sh` durur. macOS 27'de yalnızca Komut Satırı Araçları kuruluysa, macOS 27 SDK'sı yalnızca Xcode ile gelen bir SwiftUI eklentisine ihtiyaç duyar; `build.sh` bu durumda kurulu eski bir SDK ile yeniden dener. Önce hata, ardından "Retrying with …" görmen normaldir. Koddaki 💡 yorumlarına bak: değiştirmeye değer değerleri gösterirler.

## İzinler

macOS Erişilebilirlik ya da Girdi İzleme izni isterse AppGrid'e izin ver.

## Hareketin ayarı

Sıkıştırma çok kolay ya da hiç tetiklenmiyorsa `Sources/AppGrid/PinchGestureMonitor.swift` dosyasının başındaki sabitleri (`shrinkRatio`, `minPeakSpread`, `minFingers`) değiştir.

## Sınırlar

- Hareket, Apple'ın gizli `MultitouchSupport` çerçevesini kullanır. Gelecekteki bir macOS sürümünde bozulabilir ve App Store'a girmeye engeldir.
- Yalnızca taranan klasörlerin doğrudan içindeki uygulamalar listelenir (bkz. `AppScanner.swift`).
- Sandbox yok; `build.sh` yerel kullanım için geçici imza atar. Hazır derlenmiş uygulamayı paylaşacaksan Developer ID ile imzalayıp notarize et, yoksa kullanıcılar Gatekeeper uyarısı görür.

## Destek

AppGrid ücretsiz. Beğendiysen [GitHub üzerinden destek olabilirsin](https://github.com/sponsors/ebgdev) 💙

## Katkı

Issue ve pull request'ler açıktır, bkz. [CONTRIBUTING.md](CONTRIBUTING.md). Değişiklikler [CHANGELOG.md](CHANGELOG.md) dosyasında.

## Lisans

MIT © 2026 ebgdev, bkz. [LICENSE](LICENSE).
