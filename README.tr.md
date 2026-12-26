<div align="center">
  <img src="docs/icon.png" width="128" alt="">
  <h1>Fiske</h1>
  <p>Magic Mouse için ek hareketler, küçük bir menü çubuğu uygulamasında.</p>
  <p><a href="README.md">English</a> · Türkçe</p>
</div>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/tr/gestures-dark.png">
  <img src="docs/tr/gestures-light.png" alt="Fiske ayarları: solda farenin canlı görünümü, sağda hareketler ve eylemleri">
</picture>

Magic Mouse her parmağı algılar ama macOS bunun yalnızca birkaçını kullanır. Fiske eksik hareketleri ekler. macOS'in kendi hareketleri çalışmaya devam eder.

## Neler yapar?

| Farede | Varsayılan |
| --- | --- |
| Üç parmakla dokun | Orta tık |
| Üç parmakla sola veya sağa kaydır | Önceki veya sonraki sekme |
| Üç parmakla yukarı kaydır | Mission Control |
| Üç parmakla aşağı kaydır | Masaüstünü göster |
| <kbd>⌥</kbd> basılıyken kaydır | Sesi ayarla |

Tek ve iki parmak dokunmaya, iki ve üç parmak tıklamaya, <kbd>⌃</kbd> veya <kbd>⌘</kbd> ile kaydırmaya da görev verebilirsin. Sen seçene kadar kapalıdırlar.

- **20'den fazla eylem:** tıklamalar, sekmeler, geri ve ileri, medya, ekran görüntüsü, istediğin klavye kısayolu, uygulama veya Kestirme.
- **Uygulamaya özel ayar:** bir hareket Safari'de başka iş yapsın ya da Fiske bir oyunda dursun.
- **Ayrı kaydırma yönü ve hızı:** trackpad'e dokunmadan farenin yönünü ters çevir.
- **Menü çubuğunda pil:** bitmeden uyarır, çünkü Magic Mouse şarj olurken kullanılamaz.
- **Canlı görünüm:** parmaklarını ve algılanan hareketi anında gör.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/tr/scrolling-dark.png">
  <img src="docs/tr/scrolling-light.png" alt="Kaydırma ayarları: yön, hız ve tuşlar">
</picture>

## Kurulum

macOS 14 veya üstü ile Xcode 15 veya üstü gerekir.

```bash
git clone https://github.com/musttoprak/fiske.git
cd fiske
scripts/build.sh
cp -R build/Fiske.app /Applications/
open /Applications/Fiske.app
```

Ardından **Sistem Ayarları → Gizlilik ve Güvenlik → Erişilebilirlik** bölümünde Fiske'ye izin ver. Uygulama seni oraya götürür.

Yeniden derlediğinde macOS bu izni tekrar isteyebilir. Bunu önlemek için kendi sertifikanla imzala: `SIGN_IDENTITY="Apple Development" scripts/build.sh`.

## Gizlilik

Fiske internete bağlanmaz ve veri toplamaz. Erişilebilirlik izni, tıklama ve kaydırmayı değiştirmek ve senin yerine kısayollara basmak için gerekir. Yalnızca fare tıklamalarını, sürüklemeyi ve kaydırmayı dinler; yazdıklarını dinlemez.

## Bilmen gerekenler

- **Apple'ın özel bir çatısını kullanır.** macOS'te faredeki parmakları okumanın resmi bir yolu yok, bu yüzden Fiske `MultitouchSupport` yükler. Bir macOS güncellemesi hareketleri bozabilir ve uygulama Mac App Store'a giremez.
- **Farede duran parmaklar da tıklamaya sayılır.** Fareyi iki ya da üç parmakla tutuyorsan iki ve üç parmak tıklamayı kapalı bırak.
- **Parlaklık** yalnızca Apple ekranlarında çalışır.
- **Denenen ortam:** Magic Mouse 2, macOS 27. Diğer Magic Mouse modelleri de çalışmalı; çalışmazsa bir issue aç.

Kodun yapısı ve geliştirme notları [İngilizce README](README.md#how-it-works)'de.

## Lisans

[MIT](LICENSE). Fiske'nin Apple ile bir bağı yoktur. Magic Mouse ve macOS, Apple Inc. markalarıdır.
