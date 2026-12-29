<p align="center"><img src="media/NowForever_logo-400.png" width="320" alt="Now Forever"></p>

# Now Forever

Sürüm 0.1.0

Bu oturumda ne kazandım? **WoW Forever** (1.60) ve **Classic Era** (1.15) açık dünyası için küçük bir pencere.

<p align="center"><img src="media/shot_hud.png" alt="Pencere: bu oturumun süresi, XP'si ve parası"></p>

- **Süre, XP, para** tek satırda. Üstüne gelince saatlik XP, seviyeye kalan süre, saatlik altın ve paranın nereden geldiği
  görünür: yerden toplanan, görevlerden gelen, takasla gelen (bahşiş, elden satış), ganimetin satıcı değeri. Tamir ve
  alışveriş ayrı yazılır, kazançtan düşülmez.
- **Kesilen nadirler**, yuvarlak portrelerle. İpucunda adı, yeri, saati ve düşürdükleri vardır. Görüş alanına giren nadir,
  çalar saat sesiyle haber verilir.
- **Toplananlar**: bitki, maden ve taş, deri, balık, kumaş, reagent; ikon ve sayı olarak. Üstlerindeki satıra tıklayınca
  liste gizlenir; satırdaki küçük düğme yalnızca bu listeyi sıfırlar: süre, XP ve para saymaya devam eder, oturumun kaydında
  hepsi durur.
- **Arananlar (Wanted)**: sana saldıran karşı taraf oyuncusu; sınıfı, ırkı, seviyesi, yeri, zamanı ve kaç kez saldırdığıyla
  listeye girer. Yeni oturum listeyi silmez; her kayıt elle çıkarılabilir. Hedefin elle de eklenir; satıra tıklayınca o kişi
  için not yazılır.
- **Bana ne oldu**: hasar aldığın her savaştan sonra kim vurdu, ne kadar vurdu. Ölünce ölmeden önceki son on vuruş, oyunun
  kendi ölüm özeti gibi yazılır: kırmızı hasar, büyünün ikonu, büyü ve vuran; öldüren vuruş en üstte. Tek savaş gösterilir,
  en yenisi önce; oklar karakterin son 30 savaşı arasında gezdirir.
- **Uyarılar**: karşı taraftan biri seni hedef alınca, o oyuncu büyü yapmaya başlayınca (büyünün adıyla), biri
  yakınında gizlenince (Stealth, Prowl, Vanish, Shadowmeld, görünmezlik iksirleri) ve Arananlar listesinden biri yakınında
  görününce. Ekranda, sohbette ve sesle; her biri ayardan kapanır.
- **Biten görevler**, verdikleri XP ve parayla.
- **Oturumlar**: yuvarlak ok istediğin an yenisini başlatır. `/reload` bir şeyi değiştirmez; yarım saatten uzun aradan sonra
  yenisi kendiliğinden başlar (ayardan kapanır). Her karakterin son 50 oturumu listede durur; her biri süresini, XP'sini ve
  parasını saatlik hızıyla, kestiği nadirleri ve topladıklarını gösterir.
- **Dungeon Book Forever** varsa zindanda gizlenir, çünkü onun kendi penceresi var; saymaya devam eder.

<p align="center"><img src="media/shot_xp.png" alt="XP'nin üstüne gelince: nereden geldiği, saatlik XP ve seviyeye kalan süre"></p>

<p align="center"><img src="media/shot_sessions.png" alt="Oturumlar: bu oturum ve eskileri, her birinin kazandıkları ve topladıklarıyla"></p>

<p align="center"><img src="media/shot_wanted.png" alt="Arananlar: sana saldıran oyuncular (adları burada bulanıklaştırıldı)"></p>

<p align="center"><img src="media/shot_recap.png" alt="Bana ne oldu, ölümden sonra: son on vuruş, öldüren en üstte (vuranların adları burada bulanıklaştırıldı)"></p>

Pencere üst satırına katlanır ya da yuvarlak bir saat ikonuna küçülür; ikona tıklayınca yine açılır. Savaşta gizlenebilir (ayar,
başta kapalı). Yeri, boyutu ve ne zaman görüneceği oyunun Düzen Modu'nda ayarlanır. Dil oyunun dilini izler: İngilizce ya da Türkçe.

<p align="center"><img src="media/shot_settings.png" alt="Ayarlar"></p>

| Komut | |
| --- | --- |
| `/now` | pencereyi aç / kapat (minimap düğmesi de) |
| `/now sessions` | eski oturumlar (minimap düğmesine sağ tık da) |
| `/now wanted` | sana saldıranlar |
| `/now wanted add` | hedefini o listeye ekle |
| `/now recap` | bana ne oldu: son savaşlar ve ölümler |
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

Uyarılar senin görebileceğini görür. "Seni hedef aldı" için düşmanın isim plakası ekranda olmalı (düşman isim plakalarını aç),
ya da düşman senin hedefin, odağın ya da farenin altında olmalı. Büyü de aynı yoldan, başladığı anda haber verilir: "seni
hedef aldı, Fireball yapıyor". Bilinen büyünün değil, büyüyü yapanın hedefidir; seni hedef almışken kendini iyileştiren düşman
da haber verilir. Yapma süresi olmayan büyü uyarı vermez. **Classic Era** büyüyü addonlara söyler. **WoW Forever**
başka oyuncunun büyüsünü addonlara okutmaz, yalnızca göstermelerine izin verir: orada ad, oyunun uyarılarının hemen altında
onlar gibi görünen, addonun kendi satırında yazar; sohbette ise "büyü yapıyor" yazar. Bir dövüş tek haberdir: aynı
oyuncunun sonraki büyüleri, 20 saniye büyüsüz geçmeden yeniden söylenmez. Gizlenen düşman **Classic Era**'da savaş kaydından
duyulur: görünsün görünmesin, kaydın yettiği uzaklıkta. **WoW Forever**'da yalnızca zaten seçebildiğin düşman, üstündeki
etkiden yakalanır; hiç göremediğin bir rogue'u addon da göremez. Savaş alanlarında, güvenli bölgelerde ve ölüyken uyarı gelmez.
Arananlar listesindeki biri de aynı yoldan fark edilir; Classic Era'da ayrıca savaş kaydının yettiği uzaklıkta yaptığı her şeyden.
Nadir, oyun onu sana gösterince haber verilir: hedefin olunca, farenin altına girince ya da isim plakası açılınca. İsim plakaları
kapalıysa geç bulunur.

"Bana ne oldu" **Classic Era**'da savaş kaydından vuruş vuruş okunur. **WoW Forever**'da savaşın toplamlarını savaş bitince
oyunun hasar ölçeri, son vuruşları da oyunun ölüm özeti verir: oyun kaç vuruş sakladıysa o kadar, en çok on. Hasar ölçeri
kapalıysa orada yalnızca ölümler yazılır; toplam da son vuruşların toplamıdır.

## Testler

`cd tools/test; npm install; npm test`: söz dizimi, kurallar ve iki istemcide sahte oyun. Mantığı sınar, görünüşü değil.

## Emeği geçenler

[LibEditMode](https://github.com/p3lim-wow/LibEditMode), Adrian L Lange; değiştirilmeden, lisansıyla. Oyunda çizilen her şey oyunun kendi
görselidir; logo bizimdir. World of Warcraft Blizzard Entertainment'ındır.
