# AGENTS.md — Yenilik Algoritması

Bu dosya, bu repoda çalışan insanlar ve yapay zekâ ajanları (Claude, Codex vb.)
için projenin kurallarıdır. `CLAUDE.md` bu dosyaya sembolik bağdır.

## Proje

Bu repoda iki uygulama var:

- **`ruby kvkk.rb` (güncel ödev, Vaka 21):** Kişiselleştirme ↔ KVKK. Karar modeli her müşteri
  alanı için Gerekli/Maskele/Sil/Hiçbiri seçer; maskeleme katmanı (TRIZ #2 Çıkarma, #24 Aracı,
  koşulda ayırma) uygulanır; öneri isabeti ve yeniden tanınma oranı 5+ koşuda ölçülür.
- **`ruby yenilik.rb` (önceki ödev):** Yazılım Mühendisliği için Yenilik Algoritması.
Niyet → Problem → Çelişki → TRIZ Çözüm → Karne akışında kullanıcının seçimlerini
bir System 1 karar modelinin (TypeSafe Jev / Gemini Decision) kalibreli
olasılıklarıyla karşılaştırır.

## Komutlar

| İş | Komut |
| --- | --- |
| KVKK vakası (canlı demo) | `ruby kvkk.rb` |
| KVKK vakası, yalnızca model + ölçüm | `ruby kvkk.rb --otomatik` |
| Önceki ödev | `ruby yenilik.rb` |
| Anahtarsız demo (gerçek model değil) | `ruby yenilik.rb --demo` |
| LLM hız ölçümü olmadan | `ruby yenilik.rb --llm-yok` |
| Testler | `rake test` (boşluklu Windows yollarında da çalışır) |
| Testler (rake olmadan) | `ruby -Ilib -Itest -e 'Dir["test/*_test.rb"].each { require_relative it }'` |

Ruby sürümü: `.ruby-version` → 3.4. Yalnızca standart kütüphane: `net/http`, `uri`,
`json`, `minitest`. **Gem eklenmez** (renk ve tablo da elle yazılmıştır).

## Mimari

```
yenilik.rb                         giriş noktası (yalnızca Oyun'u çağırır)
lib/yenilik/katalog.rb             sabit seçenek kümesi: 11 problem + 14 TRIZ ilkesi + "diğer"
lib/yenilik/celiski_matrisi.rb     deterministik çelişki matrisi (iyileşen × kötüleşen → ilkeler)
lib/yenilik/karar_sonucu.rb        modelin yanıtı: durum (tamam/belirsiz/yanitsiz), olasılıklar, ms
lib/yenilik/istemciler/            Net::HTTP istemcileri: Gemini, Jev (OpenRouter), Demo
lib/yenilik/istemci_fabrikasi.rb   ENV'den sağlayıcı seçimi (fail-closed)
lib/yenilik/llm_olcer.rb           generative LLM süresini ölçer (System 1 vs 2 notu)
lib/yenilik/karne.rb               ceza, seviye, rozet hesabı (saf fonksiyonlar)
lib/yenilik/tur.rb                 4 adımlı tur; model çağrısı Thread ile paralel
lib/yenilik/oyun.rb                argümanlar, çok tur, karne ekranı
lib/yenilik/ekran.rb               ANSI renk + kutu tablo, NO_COLOR desteği
```

## KVKK vakası kuralları

- Karar modeline **değer gönderilmez**; yalnızca alan adı + `Bicim.tarif` + amaç (test bunu doğrular).
- Seçenekler ve maskeleme stratejileri `data/kvkk_*.yml` içindedir; YAML `safe_load_file(..., symbolize_names: true)` ile okunur.
- Model "Hiçbiri" derse veya yanıt vermezse alan `:karar_yok` olur: yayımlanmaz, cevap uydurulmaz.
- Rastgelelik yalnızca sentetik veri üretimindedir (`Random.new(tohum)`); karar olasılıkları her zaman modelden gelir.
- Ölçüm iddiaları en az 5 koşuya dayanır; README'deki tablo `sonuclar/olcum.md`'den gelir, elle yazılmaz.
- Kullanıcı girdisi `Integer(s, 10, exception: false)`; süre `CLOCK_MONOTONIC`; değer nesnesi `Data.define`.

## Kurallar (değiştirilemez)

1. **Gizli anahtar koda veya git geçmişine girmez.** Anahtarlar yalnızca
   `ENV.fetch` ile okunur. `.env` dosyaları `.gitignore`dadır. Commit öncesi:
   `git grep -nE "AIza|sk-or-|Bearer [A-Za-z0-9]"` boş dönmelidir.
2. **Karar modeli yerine `rand` kullanılmaz.** Demo istemcisi deterministiktir,
   yalnızca `--demo` ile açılır ve her ekranda "gerçek model değil" diye etiketlenir.
3. **Fail-closed:** Anahtar yoksa oyun başlamaz. Model yanıt vermez, reddeder,
   "diğer" derse adım **puanlanmaz** ve kullanıcı uyarılır. Güveni
   `KararSonucu::GUVEN_ESIGI` altındaysa adım puanlanır ama karnede uyarı verilir.
4. **Ruby alışkanlıkları:** sessiz nil tuzaklarına karşı `fetch` / `dig` / `&.`;
   alan modelinde anahtarlar **Symbol**, API sınırında **String**. Bilinmeyen
   API String'leri asla Symbol'e çevrilmez (yalnızca bilinen seçenek tablosuyla eşlenir).
   Enumerable ve bloklar (`sort_by`, `max_by`, `filter_map`, `select`) tercih edilir.
5. **Yasak:** monkey patch (çekirdek sınıfları açmak) ve `method_missing`.
6. **Testler ağa çıkmaz.** HTTP katmanı `tasiyici:` ile enjekte edilir;
   testler `SahteIstemci` veya sahte taşıyıcı kullanır. Tüm testler yeşil kalmadan commit yok.
7. Seçenek sırası her turda karıştırılır (Jev'in ilk seçeneği kayırma eğilimine karşı).

## Değişiklik yaparken

- Matrise hücre eklerken: anahtarlar `Katalog`da tanımlı olmalı; `celiski_matrisi_test.rb`
  her çiftin 4 benzersiz aday verdiğini doğrular.
- Puanlama kuralını değiştirirken önce `test/karne_test.rb`'yi güncelle; ödevdeki örnek
  satır ("2. güçlü seçenek → 2 ceza") testle sabitlenmiştir.
- API uç noktaları ortam değişkeniyle ezilebilir: `GEMINI_DECISIONS_URL`,
  `OPENROUTER_DECISIONS_URL`, model adları: `GEMINI_DECISION_MODEL`, `JEV_MODEL`.
