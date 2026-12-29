# Now Forever

Summary: What did you earn this session? Time, XP and gold, rares and their drops, what you gathered, and who attacked you. For WoW Forever and Classic Era.

**Know what your session earned, and who attacked you.** For WoW Forever (1.60.1) and WoW Classic Era (1.15.9).

![Know what you earned](https://raw.githubusercontent.com/aktalaybilisim/NowForever/main/media/gallery/01_hero.jpg)

A small window counts while you play: the time, the XP and the gold of this session, the rares you killed with what they
dropped, and everything you gathered. A player of the other faction who attacks you goes on a list, and after a fight you
see who hit you and for how much.

No more guessing how long the next level takes. No more wondering whether the last hour paid. No more "who was that?"
after you were killed from behind.

## In short

- **Time, XP and gold of this session.** With what came per hour, and how long it is to the next level.
- **Rares and their drops.** Every rare you kill is kept with what it dropped. One that comes into view is announced.
- **Everything you gathered.** Herbs, ore, leather, fish, cloth and reagents, each with its count.
- **Who attacked you.** Players of the other faction who hit you stay on a list. After a death you see the last ten blows.
- **Warnings.** When an enemy player takes you as the target, starts a spell or hides near you.
- **Free, no ads.** In English and Turkish.

## Know your pace

![Know your pace](https://raw.githubusercontent.com/aktalaybilisim/NowForever/main/media/gallery/02_pace.jpg)

- Point at **XP** for the XP per hour and the time to the next level.
- Point at **Money** for the gold per hour and where it came from: looted, from quests, from trades (a tip, a sale by
  hand), and the vendor value of your loot.
- Repairs and purchases are listed apart. They never lower what you earned.
- The quests you finished are counted too, with the XP and the money they gave.

## Rares, with their drops

- Each rare you kill stays in the window as a round portrait. Point at it for its name, the place, the time and what it
  dropped.
- A rare that comes into view is announced on the screen, with the sound of an alarm clock. You can switch that off.
- A rare is known while it is your target, under your mouse or shows its nameplate. Its drops are read from the loot
  window, so a rare you did not loot shows none.

## Everything you gathered

- Herbs, ore and stone, leather, fish, cloth and reagents, as icons with a count.
- A click on the word above them hides the list.
- The small button in the same row empties the list alone: time, XP and money go on counting, and the session's record keeps
  everything.

## Every session, kept

![Every session, kept](https://raw.githubusercontent.com/aktalaybilisim/NowForever/main/media/gallery/05_sessions.jpg)

- The round arrow starts a new session at any time. After a break of more than half an hour a new one starts by itself;
  you can switch that off.
- `/reload` changes nothing: the session goes on.
- The last 50 sessions of each character are kept. Each one shows its time, XP and money with what came per hour, the
  rares it killed and what it gathered.

## Who attacked you

![Who attacked you](https://raw.githubusercontent.com/aktalaybilisim/NowForever/main/media/gallery/06_wanted.jpg)

- A player of the other faction who hits you goes on the **Wanted** list: class, race, level, place, time and how often.
- A new session does not empty it. Remove an entry by hand, add your target by hand, and click a row to write a note.
- Somebody who only stands near you or only targets you is never listed. Nobody is listed in a battleground, and duels
  with your own faction are left out.

## See it coming

- **Targets you:** a player of the other faction takes you as the target.
- **Casting:** that player starts a spell. On Classic Era the warning names the spell. WoW Forever shows the name on the
  screen, while the chat says "casting a spell".
- **Hides near you:** Stealth, Prowl, Vanish, Shadowmeld or an invisibility potion.
- **Wanted:** somebody on your list is seen near you.
- Each one comes on the screen, in the chat and with a sound, and each has a switch of its own. There are none in
  battlegrounds and sanctuaries.
- The warnings see what you could see yourself, so turn enemy nameplates on. On WoW Forever a rogue you cannot see at all
  stays unseen for the addon too.

## What killed you

![What killed you](https://raw.githubusercontent.com/aktalaybilisim/NowForever/main/media/gallery/08_what_happened.jpg)

- After a death: the last ten blows before it, written as the game's own Death Recap writes them. The one that killed you
  comes first.
- After every fight that hurt you: who hit you, and for how much.
- One fight is shown at a time, the latest first. The arrows step through the last 30 fights of the character.

## As small as you like

![As small as you like](https://raw.githubusercontent.com/aktalaybilisim/NowForever/main/media/gallery/09_clock.jpg)

- One button folds the window to its top row.
- Another shrinks it to a round clock. A click on the clock opens the window again, and pointing at it still tells you the
  time, the XP per hour and the money.
- It can hide in combat. That is off at first.

## Put it where you want

![Put it where you want](https://raw.githubusercontent.com/aktalaybilisim/NowForever/main/media/gallery/10_edit_mode.gif)

Press Esc and open **Edit Mode**. Drag the window there; it snaps to the grid. There you also choose its size and when it
shows. Dragging it by hand works at any time.

## Make it yours

![Make it yours](https://raw.githubusercontent.com/aktalaybilisim/NowForever/main/media/gallery/11_settings.jpg)

- Every warning has a switch of its own, and so has the sound.
- The money column can count the vendor value of your loot too. That is off at first; a right click on the column turns it
  on and off.
- English and Turkish. It follows the game's language, and `/now lang` changes it.

## Getting started

1. Install and start the game. The small window is on the screen.
2. Play. Point at XP or money to see your pace.
3. Click **Sessions**, **Wanted** or **Settings** at the bottom of the window. They open the big one, which also has
   **What happened**.
4. Turn enemy nameplates on, so that the warnings see who targets you.

| Command | What it does |
| --- | --- |
| `/now` | opens or closes the window (the minimap button does too) |
| `/now sessions` | shows the older sessions |
| `/now wanted` | shows who attacked you |
| `/now wanted add` | puts your target on that list |
| `/now recap` | shows what happened: the last fights and deaths |
| `/now new` | starts a new session |
| `/now settings` | opens the settings |
| `/now minimap` | shows or hides the minimap button |
| `/now place` | puts the window back in its first place |
| `/now lang en` | changes the language (`en`, `tr` or `auto`) |

## Questions

**Does it do anything by itself?**
It counts, lists and warns. It never writes to other players, and it never targets or clicks anything for you.

**What happens in a fight?**
It goes on counting. If you want, the window hides while you fight. Afterwards **What happened** has who hit you.

**How do I get rid of one warning?**
Type `/now settings` and untick it. The sound has a switch of its own.

**Why was a rare or an attacker missed?**
WoW Forever does not let addons read the combat log. A rare must have been your target, under your mouse or shown its
nameplate. An attacker is known from the game's own damage meter after the fight, so an attack that did no damage is not
seen.

**Does it work with your other addons?**
Yes. In a dungeon the window hides when Dungeon Book Forever is there, which has a run window of its own; it goes on
counting. With PWui Forever the windows take its theme.

**How do I hide the minimap button?**
Shift + left click on it, or type `/now minimap`. The same command brings it back.

## Feedback

Write a comment here or open an issue on [GitHub](https://github.com/aktalaybilisim/NowForever/issues). If a rare was
missed, target it and add what `/now rare` prints.

Some of the pictures are drawn to show how a feature works; those say so in their corner.

Edit Mode support uses [LibEditMode](https://github.com/p3lim-wow/LibEditMode), under its own license.

---

## Türkçe

**Oturumunuzun ne kazandırdığını ve size kimin saldırdığını bilin.** WoW Forever (1.60.1) ve WoW Classic Era (1.15.9) için.

Siz oynarken küçük bir pencere sayar: bu oturumun süresi, XP'si ve altını, kestiğiniz nadirler ve düşürdükleri, topladığınız
her şey. Size saldıran karşı taraf oyuncusu bir listeye girer; savaştan sonra kimin ne kadar vurduğunu görürsünüz.

Bir sonraki seviyeye ne kadar kaldığını tahmin etmek yok. Son bir saat değdi mi diye düşünmek yok. Arkadan öldürüldükten
sonra "o kimdi?" diye sormak yok.

### Kısaca

- **Bu oturumun süresi, XP'si ve altını.** Saatte ne kadar geldiği ve bir sonraki seviyeye kalan süreyle.
- **Nadirler ve düşürdükleri.** Kestiğiniz her nadir, düşürdükleriyle saklanır. Görüş alanınıza giren nadir haber verilir.
- **Topladığınız her şey.** Bitki, maden, deri, balık, kumaş ve reagent; her biri sayısıyla.
- **Size kim saldırdı.** Size vuran karşı taraf oyuncuları bir listede kalır. Ölünce son on vuruşu görürsünüz.
- **Uyarılar.** Bir düşman oyuncu sizi hedef alınca, büyü yapmaya başlayınca ya da yakınınızda gizlenince.
- **Ücretsiz, reklamsız.** İngilizce ve Türkçe.

### Hızınızı bilin

- Saatlik XP ve bir sonraki seviyeye kalan süre için **XP**'nin üstüne gelin.
- Saatlik altın ve nereden geldiği için **Para**'nın üstüne gelin: ganimetten, görevlerden, takaslardan (bahşiş, elden
  satış) ve ganimetinizin satıcı değeri.
- Tamir ve alışveriş ayrı yazılır. Kazandığınızı hiç düşürmez.
- Bitirdiğiniz görevler de sayılır, verdikleri XP ve parayla.

### Nadirler ve düşürdükleri

- Kestiğiniz her nadir pencerede yuvarlak bir portre olarak kalır. Üstüne gelince adı, yeri, saati ve ne düşürdüğü yazar.
- Görüş alanınıza giren nadir ekranda, çalar saat sesiyle haber verilir. İsterseniz kapatırsınız.
- Nadir; hedefinizken, farenizin altındayken ya da isim plakası görünürken tanınır. Düşürdükleri ganimet penceresinden
  okunur; ganimetini almadığınız nadirde bir şey yazmaz.

### Topladığınız her şey

- Bitki, maden ve taş, deri, balık, kumaş ve reagent; sayılarıyla ikon olarak.
- Üstlerindeki yazıya tıklayınca liste gizlenir.
- Aynı satırdaki küçük düğme yalnızca listeyi sıfırlar: süre, XP ve para saymaya devam eder, oturumun kaydı her şeyi tutar.

### Her oturum saklanır

- Yuvarlak ok istediğiniz an yeni oturum başlatır. Yarım saatten uzun bir aradan sonra yenisi kendiliğinden başlar;
  isterseniz kapatırsınız.
- `/reload` hiçbir şeyi değiştirmez: oturum devam eder.
- Her karakterin son 50 oturumu saklanır. Her birinde süresi, XP'si ve parası saatlik hızıyla, kestiği nadirler ve
  topladıkları yazar.

### Size kim saldırdı

- Size vuran karşı taraf oyuncusu **Arananlar** listesine girer: sınıfı, ırkı, seviyesi, yeri, saati ve kaç kez saldırdığı.
- Yeni oturum listeyi boşaltmaz. Bir kaydı elle silin, hedefinizi elle ekleyin, not yazmak için satıra tıklayın.
- Yalnızca yakınınızda duran ya da yalnızca sizi hedef alan kimse listeye girmez. Savaş alanlarında kimse listelenmez,
  kendi tarafınızla düellolar sayılmaz.

### Geleni görün

- **Sizi hedef aldı:** karşı taraftan bir oyuncu sizi hedef alır.
- **Büyü yapıyor:** o oyuncu bir büyüye başlar. Classic Era'da uyarı büyünün adını söyler. WoW Forever'da ad ekranda
  yazar, sohbette "büyü yapıyor" denir.
- **Yakınınızda gizlendi:** Stealth, Prowl, Vanish, Shadowmeld ya da görünmezlik iksiri.
- **Aranan:** listenizdeki biri yakınınızda görülür.
- Her biri ekranda, sohbette ve sesle gelir; her birinin kendi düğmesi vardır. Savaş alanlarında ve güvenli bölgelerde
  uyarı verilmez.
- Uyarılar sizin görebildiğinizi görür; düşman isim plakalarını açın. WoW Forever'da hiç göremediğiniz bir rogue'u eklenti
  de göremez.

### Sizi ne öldürdü

- Ölünce: ölümden önceki son on vuruş, oyunun kendi Death Recap penceresindeki gibi yazılır. Sizi öldüren vuruş en üsttedir.
- Canınızı yakan her savaştan sonra: kim vurdu, ne kadar vurdu.
- Her seferinde bir savaş gösterilir, en yenisi önce. Oklarla karakterin son 30 savaşı arasında gezersiniz.

### İstediğiniz kadar küçük

- Bir düğme pencereyi üst satırına katlar.
- Bir başkası onu yuvarlak bir saate küçültür. Saate tıklayınca pencere yine açılır; üstüne gelince süreyi, saatlik XP'yi
  ve parayı yine görürsünüz.
- Savaşta gizlenebilir. Bu ayar başta kapalıdır.

### İstediğiniz yere koyun

Esc'ye basıp **Düzen Modu**'nu açın. Pencereyi orada sürükleyin; ızgaraya yapışır. Boyutunu ve ne zaman görüneceğini de
orada seçersiniz. Elle sürüklemek her zaman çalışır.

### Kendinize göre ayarlayın

- Her uyarının kendi düğmesi vardır, sesin de.
- Para sütunu ganimetinizin satıcı değerini de sayabilir. Başta kapalıdır; sütuna sağ tıklayınca açılır ve kapanır.
- İngilizce ve Türkçe. Oyunun dilini izler, `/now lang` ile değiştirirsiniz.

### Başlarken

1. Kurun ve oyunu başlatın. Küçük pencere ekrandadır.
2. Oynayın. Hızınızı görmek için XP'nin ya da paranın üstüne gelin.
3. Pencerenin altındaki **Oturumlar**, **Arananlar** ya da **Ayarlar** yazısına tıklayın. Büyük pencereyi açarlar;
   **Bana ne oldu** sayfası da oradadır.
4. Düşman isim plakalarını açın; uyarılar sizi kimin hedef aldığını böyle görür.

| Komut | Ne yapar |
| --- | --- |
| `/now` | pencereyi açar ya da kapatır (minimap düğmesi de) |
| `/now sessions` | eski oturumları gösterir |
| `/now wanted` | size saldıranları gösterir |
| `/now wanted add` | hedefinizi o listeye ekler |
| `/now recap` | ne olduğunu gösterir: son savaşlar ve ölümler |
| `/now new` | yeni oturum başlatır |
| `/now settings` | ayarları açar |
| `/now minimap` | minimap düğmesini gösterir ya da gizler |
| `/now place` | pencereyi ilk yerine koyar |
| `/now lang tr` | dili değiştirir (`en`, `tr` ya da `auto`) |

### Sorular

**Kendiliğinden bir şey yapar mı?**
Sayar, listeler ve uyarır. Diğer oyunculara hiç yazmaz; sizin yerinize hiçbir şeyi hedef almaz ya da tıklamaz.

**Savaşta ne olur?**
Saymaya devam eder. İsterseniz pencere siz savaşırken gizlenir. Sonrasında **Bana ne oldu** sayfasında kimin vurduğu yazar.

**Tek bir uyarıdan nasıl kurtulurum?**
`/now settings` yazın ve işaretini kaldırın. Sesin kendi düğmesi vardır.

**Bir nadir ya da saldırgan neden kaçtı?**
WoW Forever, eklentilerin savaş kaydını okumasına izin vermez. Nadirin hedefiniz olması, farenizin altında olması ya da isim
plakasının görünmesi gerekir. Saldırgan, savaştan sonra oyunun kendi hasar sayacından öğrenilir; hasar vermeyen bir saldırı
görülmez.

**Diğer eklentilerinizle çalışır mı?**
Evet. Zindanda Dungeon Book Forever varsa pencere gizlenir, çünkü onun kendi tur penceresi vardır; saymaya devam eder. PWui
Forever varsa pencereler onun temasını alır.

**Minimap düğmesini nasıl gizlerim?**
Üstüne Shift + sol tıklayın ya da `/now minimap` yazın. Aynı komut geri getirir.

### Geri bildirim

Buraya yorum yazın ya da [GitHub](https://github.com/aktalaybilisim/NowForever/issues) üzerinden bildirin. Bir nadir
kaçtıysa onu hedef alın ve `/now rare` çıktısını ekleyin.

Resimlerin bir kısmı, özelliğin nasıl çalıştığını göstermek için çizildi; bunların köşesinde yazar.

Düzen Modu desteği, kendi lisansıyla [LibEditMode](https://github.com/p3lim-wow/LibEditMode) kütüphanesini kullanır.
