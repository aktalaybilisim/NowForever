# Now Forever

Sürüm 0.1.0 (yayınlanmadı)

Bu oturumda ne kazandım? **WoW Forever** (1.60) ve **Classic Era** (1.15) açık dünyası için küçük bir pencere.

- **Süre, XP, para** tek satırda. Üstüne gelince saatlik XP, seviyeye kalan süre, saatlik altın ve paranın nereden geldiği
  görünür: yerden toplanan, görevlerden gelen, ganimetin satıcı değeri. Tamir ve alışveriş ayrı yazılır, kazançtan düşülmez.
- **Kesilen nadirler**, yuvarlak portrelerle. İpucunda adı, yeri, saati ve düşürdükleri vardır.
- **Toplananlar**: bitki, maden ve taş, deri, balık, kumaş, reagent; ikon ve sayı olarak.
- **Arananlar (Wanted)**: sana saldıran karşı taraf oyuncusu; sınıfı, ırkı, seviyesi, yeri, zamanı ve kaç kez saldırdığıyla
  listeye girer. Yeni oturum listeyi silmez; her kayıt elle çıkarılabilir.
- **Biten görevler**, verdikleri XP ve parayla.
- **Oturumlar**: yuvarlak ok istediğin an yenisini başlatır. `/reload` bir şeyi değiştirmez; yarım saatten uzun aradan sonra
  yenisi kendiliğinden başlar (ayardan kapanır). Her karakterin son 50 oturumu listede durur.
- **Dungeon Book Forever** varsa zindanda gizlenir, çünkü onun kendi penceresi var; saymaya devam eder.

Pencere üst satırına katlanır ya da yuvarlak bir saat ikonuna küçülür; ikona tıklayınca yine açılır. Savaşta gizlenebilir (ayar,
başta kapalı). Yeri, boyutu ve ne zaman görüneceği oyunun Düzen Modu'nda ayarlanır. Dil oyunun dilini izler: İngilizce ya da Türkçe.

| Komut | |
| --- | --- |
| `/now` | pencereyi aç / kapat (minimap düğmesi de) |
| `/now sessions` | eski oturumlar (minimap düğmesine sağ tık da) |
| `/now wanted` | sana saldıranlar |
| `/now new` | yeni oturum başlat |
| `/now settings` | ayarlar |
| `/now minimap` | minimap düğmesini göster / gizle (Shift + sol tık gizler) |
| `/now place` | pencereyi ilk yerine koy |
| `/now lang en`, `tr`, `auto` | dil |
| `/now rare` | oyunun hedefin hakkında ne söylediğini yaz (hata bildirmek için) |

## Bilemeyeceği şeyler

WoW Forever eklentilere savaş kaydını okutmaz. Nadir bir yaratık hedefin, farenin altında ya da isim plakası açıkken tanınır;
kesildiği de oyunun kendi mesajından, gözünün önünde ölmesinden ya da cesedinin yağmalanmasından anlaşılır. Bunların hiçbiri
olmazsa kaçar. Düşenler ganimet penceresinden okunur; yağmalanmayan nadirin eşyası yazılmaz.

Saldıranlar da bu yüzden iki yoldan bilinir. **WoW Forever**'da oyunun kendi hasar ölçeri savaştan sonra kimden hasar aldığını,
ölüm özeti de seni kimin öldürdüğünü söyler. Hasar vermeyen saldırı (sap, ıska) görülmez. Hasar ölçeri kapalıysa (Seçenekler >
Advanced Options > Damage Meter) sen vurulurken savaşta olan ve seni hedef alan düşman "kesin değil" diye yazılır. **Classic
Era**'da savaş kaydı okunur: sana ya da hayvanına gelen her vuruş, ıska ve lanet; ama yalnız düşmanın hayvanından geleni değil.
Yakınında olmak ya da yalnızca seni hedef almak kimseyi listeye sokmaz. Önce senin saldırdığın ve karşılık veren de listeye girer;
savaş alanlarında kimse yazılmaz. Kendi tarafınla düello sayılmaz.

## Testler

`cd tools/test; npm install; npm test`: söz dizimi, kurallar ve iki istemcide sahte oyun. Mantığı sınar, görünüşü değil.

## Emeği geçenler

[LibEditMode](https://github.com/p3lim-wow/LibEditMode), Adrian L Lange; değiştirilmeden, lisansıyla. Çizilen her şey oyunun kendi
görselidir. World of Warcraft Blizzard Entertainment'ındır.
