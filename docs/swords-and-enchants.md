# Kılıçlar ve Enchant Sistemi (taslak, 6 Ara 2026)

Olasılıklar henüz kesin değil. Bu doküman kılıçların içeriğini, enchant'ları ve görünüş kurallarını tanımlar.
Ayarlar: `src/shared/Config/Swords.luau` (kılıçlar) ve `src/shared/Config/Enchants.luau` (enchant'lar).

## Özet

- **5 kılıç**, her birinin kendi teması ve rengi var.
- Her kılıçta **7 enchant**: 1 ortak (**Sharpness**, düz hasar) + **6 o kılıca özel**. Toplam 35.
- Özel enchant'lar kılıçlar arasında **kesişmez**: buz sadece Steel, ateş sadece Captain's'ta çıkar.
- Enchant'lar 3. adadaki enchant istasyonunda, şansa bağlı çevirmeyle (roll) gelir.
- Görünüşü enchant'ın **seviyesi** belirler, rengi kılıcın **teması**. Model aynı kalır.

## Kılıçlar

| # | Id | İsim | Tema / renk | Hasar | Bekleme | Menzil | Hissi | Nasıl alınır |
|---|---|---|---|---|---|---|---|---|
| 1 | RustyCutlass | Rusty Cutlass | Hurda, pas / turuncu-kahve | 10 | 0.7 | 6.5 | Başlangıç | Bedava |
| 2 | SteelCutlass | Steel Cutlass | Buz, kuzey çeliği / açık mavi | 18 | 0.6 | 7 | Dengeli | Dükkân |
| 3 | CaptainCutlass | Captain's Cutlass | Barut, ateş / turuncu-kırmızı | 30 | 0.55 | 7.5 | Hızlı, keskin | Dükkân (pahalı) |
| 4 | BoneCleaver | Bone Cleaver | Lanet, ruh / hayalet yeşili | 46 | 0.8 | 8 | Ağır, yavaş, büyük itme | Kaptan korsandan drop |
| 5 | Tidecaller | Tidecaller | Okyanus, fırtına / turkuaz-mor | 34 | 0.45 | 8 | En hızlı, en yüksek saniye başı hasar | İnci + nadir balıkla üretilir |

1–3 mevcut değerler; 4–5 taslak. Bone Cleaver ve Tidecaller sayılarla değil hisle ayrılır:
biri yavaş ama tek vuruşu sert, diğeri hızlı ve seri.

## Enchant'lar (seviye 1 = en sık, 7 = en nadir)

### Ortak: Sharpness (tüm kılıçlar, seviye 1)
Düz hasar artışı. Her kılıçta en sık çıkan enchant.

### 1. Rusty Cutlass: hurda teması (yeni oyuncuya ekonomi ve yardımcı etkiler)
| Sv | Id | Etki |
|---|---|---|
| 1 | Sharpness | Düz hasar |
| 2 | Jagged | Kanama: 3 sn boyunca az hasar |
| 3 | Scavenger | Düşman öldürünce ekstra altın |
| 4 | Quickdraw | Saldırı hızı artar |
| 5 | Brawler | 3. vuruş (saplama) düşmanın kılıç kaldırmasını iptal eder |
| 6 | LuckyHook | Düşmandan inci düşme şansı |
| 7 | Tetanus | Her vuruş zehir biriktirir, 5'te pas bulutu patlar |

### 2. Steel Cutlass: buz teması
| Sv | Id | Etki |
|---|---|---|
| 1 | Sharpness | Düz hasar |
| 2 | Chill | Vuruş hafifçe yavaşlatır |
| 3 | IceEdge | Yavaşlamış düşmana ekstra hasar |
| 4 | FrostGuard | Vuruştan sonra kısa süre daha az hasar alırsın |
| 5 | IceShard | 3. vuruş önüne buz parçası fırlatır |
| 6 | Shatter | Yavaşlamış düşman ölünce patlar, çevresini yavaşlatır |
| 7 | Permafrost | Her X vuruşta düşmanı tamamen dondurur, yerde buz izi kalır |

### 3. Captain's Cutlass: barut ve ateş teması
| Sv | Id | Etki |
|---|---|---|
| 1 | Sharpness | Düz hasar |
| 2 | Ember | Yakma |
| 3 | PowderBurn | Yanan düşmana ekstra hasar |
| 4 | Flintlock | 3. vuruşta kısa menzilli tabanca atışı |
| 5 | Broadside | Kombo bitince önünde koni şeklinde patlama |
| 6 | PowderKeg | Düşman ölünce patlar, yakındakilere hasar verir |
| 7 | DragonsBreath | Savuruşlar ateş dalgası bırakır, kılıç alev alır |

### 4. Bone Cleaver: lanet teması (savaşta hayatta kalma)
| Sv | Id | Etki |
|---|---|---|
| 1 | Sharpness | Düz hasar |
| 2 | Leech | Her vuruşta az can çalma |
| 3 | Hex | Lanetlenen düşman daha fazla hasar alır |
| 4 | Dread | Şansla düşman kısa süre korkup kaçar |
| 5 | SoulHarvest | Öldürünce can + kısa süreli hız |
| 6 | PhantomStep | Saplamada hayalet atılma, düşmanların içinden geçer |
| 7 | UndyingCrew | Öldürdüğün iskelet kısa süre senin için savaşır |

### 5. Tidecaller: okyanus teması (balıkçılığa geri bağlanır)
| Sv | Id | Etki |
|---|---|---|
| 1 | Sharpness | Düz hasar |
| 2 | Riptide | Vuruş düşmanı sana doğru çeker |
| 3 | SeaSpray | Su sıçraması, çevreye küçük hasar |
| 4 | Stormcall | 3 hedefe zincirleme şimşek |
| 5 | TidalWave | Kombo bitince dalga, düşmanları iter |
| 6 | FishersBlessing | Kılıç sendeyken balık şansı artar |
| 7 | KrakensWrath | 3. vuruşta yerden dokunaç çıkar ve alanı tutar (Abyssal oltanın sis efekti) |

## Görünüş: model aynı, parlama değişir

Görünüşü enchant'ın **seviyesi** belirler, rengi kılıcın **teması**. Her seviye bir öncekinin üstüne ekler:

| Sv | Eklenen görsel |
|---|---|
| 1 | Değişiklik yok (sadece ismin rengi) |
| 2 | Kılıç ağzında tema renginde hafif parlama |
| 3 | + Savurma izi (trail) tema renginde |
| 4 | + Kılıcın üstünde süzülen parçacıklar |
| 5 | + Nabız gibi parlayan ışık + vuruşta özel efekt |
| 6 | + Oyuncunun etrafında aura |
| 7 | + Yeni doku (aynı model, Meshy Retexture) + sunucu duyurusu + öldürme efekti |

Meshy işi: 5 kılıç modeli + 5 retexture (seviye 7) = 10.
Parçacık, ışık ve sis kodu `RodModelBuilder.addFx`'te hazır; kılıçlarda tekrar kullanılacak.

## Kurallar

- Her kılıçta **1 enchant yuvası**; enchant o kılıca bağlı. Kılıç değiştirince her kılıç kendi enchant'ını korur.
- **Etki gücü kılıçla ölçeklenir** (`Enchants.SwordPower`). Rusty'deki Tetanus, Captain'daki Dragon's Breath'ten zayıftır;
  nadir enchant'lı başlangıç kılıcı üst kılıçları geçmemeli.
- **Tetiklenen etkilerin bekleme süresi var** (dondurma, korkutma, patlama). Yoksa düşman sürekli donmuş kalır.
- **Boss'lar** donmaz ve korkmaz, sadece yavaşlar.
- Etkiler mevcut savaş mekaniklerine bağlanır: 3 vuruşluk kombo, 3. vuruştaki saplama,
  düşmanın kılıcı kaldırıp beklediği an ve yere çaktıktan sonraki savunmasız anı.

## Kodlaması zor olanlar (en sona)

- **UndyingCrew:** müttefik iskelet yapay zekâsı.
- **KrakensWrath:** dokunaç modeli ve animasyonu.
- **PhantomStep:** düşmanların içinden geçme (çarpışma grupları).

## Meshy modelleri

Dosyalar `meshy_output/<Id>.fbx` (git'e girmez). Ayarlar: Triangle, 3000–5000 poligon, Texture + PBR açık, 2K, Pose kapalı.
Gemini'ye her kılıç için: tek kılıç, yan görünüş, yatay, düz gri arka plan, **parlamasız** (parlamayı enchant'lar ekler).
Model gelince `ReplicatedStorage.Assets.Swords.<Id>` altına konur (Handle + TrailBase/TrailTip); `SwordModelBuilder` onu kullanır.

## Henüz karar verilmedi

- Olasılıklar (seviye başına "1 in X").
- Enchant şansının kaynağı (öneri: inci, nadir balık kurban etme, şans iksiri; olta şansından ayrı).
- Çevirme maliyeti, auto-roll ve "şu seviyede dur" ayarı.
- Etki sayıları (yüzdeler, süreler, bekleme süreleri).
