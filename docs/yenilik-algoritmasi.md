# Yazılım Mühendisliği için Yenilik Algoritması

**YZM379 · Ödev (30 Kasım 2026 dersi) · Begüm Handan Demir**

`ruby yenilik.rb` ile çalışan bir terminal oyunu. Bir yazılım mühendisliği problemini
Altshuller'in **TRIZ çelişki matrisi** ile çözüme götürür. Her adımda **senin seçimin** ile
bir **System 1 karar modelinin** (TypeSafe Jev veya Gemini Decision) kalibreli olasılıkları
karşılaştırılır ve sonunda oyunlaştırılmış bir **karne** basılır.

> Bu ödevde Ruby aracımız; **Hız + Jev (System 1) + TRIZ** merkezimiz.

---

## Hızlı başlangıç

```bash
ruby -v                       # 3.4 (.ruby-version)

# Karar modeli anahtarı. Biri yeterli (anahtar asla koda yazılmaz):
export GEMINI_API_KEY="..."       # ücretsiz katman: https://aistudio.google.com
export OPENROUTER_API_KEY="..."   # TypeSafe Jev:   https://openrouter.ai/settings/keys

ruby yenilik.rb               # oyunu başlat
rake test                     # Minitest (ağsız, sahte yanıtlarla)
```

| Seçenek | Açıklama |
| --- | --- |
| `--llm-yok` | Generative LLM hız ölçümünü atla |
| `GEMINI_LLM_MODEL` | Hız kıyası için LLM listesi (varsayılan `gemini-flash-latest,gemini-flash-lite-latest`; 429/503'te tekrar dener, sonra sıradakine geçer) |
| `--demo` | Anahtarsız arayüz denemesi. **Gerçek karar modeli değildir**, ekranda öyle etiketlenir |
| `YENILIK_SAGLAYICI=jev\|gemini` | İki anahtar da tanımlıysa hangisinin kullanılacağı (varsayılan: Jev) |

Anahtar tanımlı değilse program **fail-closed** davranır: oyunu başlatmaz, hangi
değişkenin eksik olduğunu söyler.

---

## Akış

```
Adım 1  Niyet          "Uygulamam çok yavaş"  (ya da 5 hazır senaryodan biri)
Adım 2  Problem        11 yazılım parametresi + "diğer"   ── sen seçersin ║ model paralelde seçer
Adım 3a Çelişki        "Bunu iyileştirirken ne bozulur?"  ── sen seçersin ║ model paralelde seçer
Adım 3b TRIZ çözüm     matristen 4 ilke + "diğer"         ── sen seçersin ║ model paralelde seçer
Adım 4  Karne          ceza · seviye · rozet · System 1 vs System 2 hız notu
```

- **Paralel:** Her seçim adımında model çağrısı bir `Thread` içinde, sen seçim yaparken
  başlar. Modelin cevabını karneye kadar görmezsin.
- **Kapalı seçenek kümesi:** Model aday üretmez, yalnızca `Katalog` ve `CeliskiMatrisi`nin
  verdiği sabit seçenekler arasından olasılık dağılımıyla seçer.
- **Sıra karıştırma:** TypeSafe'in dokümantasyonuna göre Jev listedeki ilk seçeneği
  kayırabiliyor ([The New Stack](https://thenewstack.io/workday-is-using-typesafes-jev-to-build-user-interfaces-on-the-fly/)).
  Bu yüzden seçenek sırası her turda karıştırılır. TRIZ diliyle bu da bir çelişki:
  hızı artıran model bir sıra önyargısı getiriyor, çözüm ilkesi ise karıştırma.

### Çelişki matrisi (yazılım uyarlaması)

| TRIZ | Yazılımdaki karşılığı |
| --- | --- |
| 9 · Hız | Performans / yanıt süresi |
| 26 · Madde miktarı | Bellek ve kaynak tüketimi |
| 27 · Güvenilirlik | Güvenilirlik / hata oranı |
| 37 · Kontrol ve ölçüm zorluğu | Kod inceleme / teknik hakimiyet |
| … | toplam 11 parametre, bkz. `lib/yenilik/katalog.rb` |

Çözüm ilkeleri, TRIZ'in 40 ilkesinden 14'ünün yazılım karşılıkları: *10 Ön eylem →
önbellekleme*, *1 Bölümleme → paralelleştirme*, *24 Aracı → soyutlama katmanı*,
*16 Kısmi eylem → kademeli doğrulama / canary*, *25 Kendi kendine hizmet → CI ve
otomatik test* vb. Matriste 30 özel hücre var. Hücresi olmayan çelişkiler, iyileşen
parametrenin genel ilkelerine düşer ve bu ekranda belirtilir.

### Puanlama

| Durum | Ceza |
| --- | --- |
| Modelin en güçlü seçeneğini seçtin | 0 |
| Modelin *k*. güçlü seçeneğini seçtin | *k* (en fazla 5) → ör. 2. güçlü = **2 ceza** |
| Model senin seçimine hiç olasılık vermedi | 5 |
| Model yanıt vermedi / reddetti / **"diğer"** dedi | **puanlanmaz** + uyarı (fail-closed) |
| Modelin güveni < %35 | puanlanır, karnede "model emin değildi" uyarısı |

**Seviyeler** (Ahilik geleneğinin yamak → çırak → kalfa → usta yolu):
0 ceza **Usta** · 1–3 **Kalfa** · 4–7 **Çırak** · 8+ **Yamak**

**Rozetler:** *Refleks Ortağı* (her adımda modelle aynı karar), *Çelişki Avcısı*
(bozulan problemi modelle aynı gördün), *Fail-Closed Bekçisi* (model gibi sen de
"hiçbiri" dedin).

Birden fazla tur oynanabilir. Oyun sonunda tüm turların özet tablosu basılır.

### Hız notu: System 1 vs System 2

Karne, her karar çağrısının süresini **ms** olarak gösterir. Adım 3b sırasında aynı soru,
bir **generative LLM**'e (Gemini Flash veya OpenRouter) serbest metinle paralel olarak
sorulur. Süresi ve ürettiği metnin uzunluğu ölçülüp karar modeliyle kıyaslanır
("karar modeli bu turda ~*N*x daha hızlı"). LLM'in cevabı oyunda kullanılmaz, yalnızca
süresi ölçülür.

---

## Örnek terminal çıktısı

> Gerçek Gemini Decision 1 API'siyle oynanmış bir tur (30 Kasım 2026, Windows / Ruby 4.0.7, senaryo 1).
> Hız kıyası, aynı soruyu serbest metinle yanıtlayan `gemini-flash-lite-latest`'e karşı ölçüldü.

```
━━ Adım 4 — Karne (Tur 1) ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Niyet: Uygulamam çok yavaş, kullanıcılar sayfaların geç açıldığından şikayet ediyor.
┌───────────────────┬─────────────────────────────────┬───────────────────────────────┬───────────────────────────────────────────────────────┬────────┬──────┐
│ Adım              │ Sen                             │ Model                         │ 2. güçlü                                              │ Süre   │ Ceza │
├───────────────────┼─────────────────────────────────┼───────────────────────────────┼───────────────────────────────────────────────────────┼────────┼──────┤
│ Adım 2 (Problem)  │ Güvenilirlik / hata oranı       │ %98 Performans / yanıt süresi │ %1 Ölçeklenebilirlik                                  │ 656 ms │ 5    │
│ Adım 3a (Çelişki) │ Bakım kolaylığı / okunabilirlik │ %30 Performans / yanıt süresi │ %22 Geliştirme ve teslim hızı                         │ 505 ms │ 5    │
│ Adım 3b (Çözüm)   │ Paralelleştirme                 │ %35 Paralelleştirme           │ %30 Önceden yastık (retry, circuit breaker, fallback) │ 368 ms │ 0 ✓  │
└───────────────────┴─────────────────────────────────┴───────────────────────────────┴───────────────────────────────────────────────────────┴────────┴──────┘
Adım 2 (Problem): Model %98 Performans / yanıt süresi dedi (2. güçlü: %1 Ölçeklenebilirlik). Sen Güvenilirlik / hata oranı dedin → 5 ceza puanı.
Adım 3a (Çelişki): Model %30 Performans / yanıt süresi dedi (2. güçlü: %22 Geliştirme ve teslim hızı). Sen Bakım kolaylığı / okunabilirlik dedin → 5 ceza puanı. (Dikkat: model emin değildi, en güçlü seçenek yalnızca %30.)
Adım 3b (Çözüm): Model %35 Paralelleştirme dedi (2. güçlü: %30 Önceden yastık (retry, circuit breaker, fallback)). Sen Paralelleştirme dedin → tam isabet, 0 ceza.

Hız notu (System 1 vs System 2)
  Karar modeli: ortalama 510 ms / karar, metin üretmeden.
  Gemini LLM (gemini-flash-lite-latest): 1300 ms, 677 karakter metin üretti (aynı soru).
  → Karar modeli bu turda ~2.5x daha hızlı.

Toplam ceza: 10  ·  Seviye: Yamak  (3/3 adım puanlandı)
```

---

## Araştırma: Fortune 500 + TypeSafe Jev kullanım senaryosu

> Kural: Tahmin etme, kaynağı olmayanı yazma. Aşağıdaki her iddia bir kaynağa bağlıdır.
> Kaynaklara 30 Kasım 2026'da erişilmiştir.

### Şirket: Workday (Fortune 500)

Workday, 2024'te Fortune 500 listesine girdi ([Workday blog](https://blog.workday.com/en-sg/workday-hits-new-milestone-conversation-with-carl-eschenbach.html))
ve [Fortune 500 şirket sayfasında](https://fortune.com/company/workday/fortune500/) listeleniyor.

**Kullanım senaryosu: Sana'da gerçek zamanlı arayüz oluşturma.**
Workday'in yapay zekâ asistanı **Sana**, Ekim 2026'daki Workday Rising'de platformun
varsayılan arayüzü oldu ([EnterpriseZine](https://enterprisezine.jp/article/detail/25449)).
Sana, kullanıcının yaptığı işe göre ekranı anlık olarak kuruyor. Örneğin maaş sorusuna bir
maaş kartı, izin talebine bir tarih seçici gösteriyor
([The New Stack, 13 Ekim 2026](https://thenewstack.io/workday-is-using-typesafes-jev-to-build-user-interfaces-on-the-fly/)).

**Hangi problemi çözüyor?** Generative UI'da yaygın yaklaşım, arayüzün kodunu bir
LLM'e baştan sona ürettirmek. Workday'in yapay zekâ direktörü ve Sana'nın kurucusu
Joel Hellermark bu yaklaşımın "quite slow" (oldukça yavaş) olduğunu söylüyor
([The New Stack](https://thenewstack.io/workday-is-using-typesafes-jev-to-build-user-interfaces-on-the-fly/)).
Kullanıcı her tuşa bastığında arayüzün yeniden belirlenmesi gerekiyor.

**Jev nasıl kullanılıyor?** Jev yeni bir arayüz üretmiyor. Workday'in **önceden tasarladığı
bileşenler** arasından, kapalı bir seçenek kümesinde olasılıkla seçim yapıyor. Hellermark'a
göre her tuş vuruşunda bir karar modeli doğru UI bileşenlerini seçiyor
([iTWire röportajı](https://itwire.com/business-it-news/data/workdays-joel-hellermark-on-jev-meta-work-and-why-ai-agents-need-deterministic-guardrails)).
Workday, TypeSafe'i tüm ürün hatlarını kapsayan bir alt işleyici (subprocessor) olarak ekledi
([The New Stack](https://thenewstack.io/workday-is-using-typesafes-jev-to-build-user-interfaces-on-the-fly/)).

**Neden LLM yerine Jev?**
1. **Hız:** Hellermark'a göre Jev ile arayüz kararı yaklaşık 300 ms'de veriliyor; eski
   uçtan uca kod üretimi "önemli ölçüde daha yavaş"
   ([iTWire](https://itwire.com/business-it-news/data/workdays-joel-hellermark-on-jev-meta-work-and-why-ai-agents-need-deterministic-guardrails)).
2. **Öngörülebilirlik:** Model yalnızca Workday'in tasarladığı bileşenlerden seçebiliyor.
   Hellermark, her şeyin bir dil modeli üzerindeki sohbet arayüzüyle yapılacağı fikrinin
   abartıldığını, insanların özel tasarlanmış bir arayüzün öngörülebilirliğini sevdiğini söylüyor
   ([iTWire](https://itwire.com/business-it-news/data/workdays-joel-hellermark-on-jev-meta-work-and-why-ai-agents-need-deterministic-guardrails)).
3. **Maliyet:** Jev çıktı token'ı ücretlendirmiyor, yalnızca girdi başına ücret alıyor
   ([OpenRouter Jev dokümanı](https://openrouter.ai/docs/guides/community/jev.md)).

**Bu projeyle bağlantısı:** Workday'in yaptığı, bu ödevdeki modelin yaptığıyla aynı:
**üretmek yerine kapalı bir kümeden seçmek.** Sana'da seçenekler UI bileşenleri, burada
TRIZ parametreleri ve ilkeleri.

### Eleştirel not: hangi iddia doğrulanmış, hangisi değil

| İddia | Durum | Kaynak |
| --- | --- | --- |
| Workday, Sana'da Jev'i üretimde kullanıyor | Workday yöneticisi basın toplantısında ve röportajda açıkladı | [The New Stack](https://thenewstack.io/workday-is-using-typesafes-jev-to-build-user-interfaces-on-the-fly/), [iTWire](https://itwire.com/business-it-news/data/workdays-joel-hellermark-on-jev-meta-work-and-why-ai-agents-need-deterministic-guardrails) |
| Jev 70–500 ms'de yanıt veriyor | **Üreticinin beyanı.** Performans iddialarının çoğu üreticiden veya sentetik testlerden geliyor | [The New Stack](https://thenewstack.io/workday-is-using-typesafes-jev-to-build-user-interfaces-on-the-fly/) |
| "Fortune 500'ün üçte biri Jev kullanıyor" | **Şirketin kendi beyanı, isim verilmedi.** Yatırımcı a16z aynı gün bu oranı %25 olarak verdi | [Bloomberg Law](https://news.bgov.com/us-law-week/andreessen-horowitz-backs-jev-maker-at-7-5-billion-value), [Implicator](https://www.implicator.ai/typesafe-ai-raises-870-million-for-jev-as-openai-amazon-and-cloudflare-ship-rivals/) |

Bu yüzden README, Fortune 500 oranını değil, **adı ve senaryosu kamuya açık olan tek
örneği (Workday)** temel alıyor.

---

## Kullanılan Decision API'leri

| | TypeSafe Jev (OpenRouter) | Gemini Decision 1 |
| --- | --- | --- |
| Uç nokta | `POST https://openrouter.ai/api/alpha/decisions` | `POST https://generativelanguage.googleapis.com/v1beta/decisions` |
| Model | `typesafe/jev-1.14` | `gemini-decision-1` |
| Bağlam alanı | `state` | `input` |
| Kimlik | `Authorization: Bearer $OPENROUTER_API_KEY` | `x-goog-api-key: $GEMINI_API_KEY` |
| Doküman | [OpenRouter Decisions API](https://openrouter.ai/docs/guides/features/decisions.md) | [Google blog](https://blog.google/innovation-and-ai/technology/developers-tools/gemini-decisions-api/), [kullanım rehberi](https://flaviocopes.com/gemini-decisions-api.md) |

İki API de aynı yanıt sözleşmesini kullanır:
`answers.<soru>.{type: "choice", choice, probabilities, confidence}`. "Hiçbiri" için
dokümanların önerdiği desen, `other` gibi bir yedek seçenek eklemektir. Bu projede
bu seçenek `diger`. Reddetme (`refusal`), eksik anahtar veya beklenmeyen tür
**"yanıt yok"** sayılır, asla olumsuz karar sayılmaz.

---

## Proje yapısı ve kurallar

Ayrıntılar için [AGENTS.md](../AGENTS.md) (`CLAUDE.md` → `AGENTS.md` sembolik bağ).

```
yenilik.rb                 giriş noktası
lib/yenilik/               modüler kaynak (katalog, matris, istemciler, karne, tur, oyun, ekran)
test/                      Minitest: matris, karne, istemci (sahte HTTP), fabrika, tur, oyun
```

- Yalnızca standart kütüphane: `net/http`, `uri`, `json`, `minitest`
- API anahtarları yalnızca `ENV.fetch` ile okunur, `.env*` dosyaları `.gitignore`da
- `dig` / `fetch` / `&.` ile nil güvenliği; alanda Symbol, API sınırında String anahtar
- Monkey patch ve `method_missing` yok
