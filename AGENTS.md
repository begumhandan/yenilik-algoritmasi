# AGENTS.md — Yenilik Algoritması

Bu dosya, bu repoda çalışan insanlar ve yapay zekâ ajanları (Claude, Codex vb.)
için projenin kurallarıdır. `CLAUDE.md` bu dosyaya sembolik bağdır.

## Proje

`ruby yenilik.rb` — Yazılım Mühendisliği için Yenilik Algoritması.
Niyet → Problem → Çelişki → TRIZ Çözüm → Karne akışında kullanıcının seçimlerini
bir System 1 karar modelinin (TypeSafe Jev / Gemini Decision) kalibreli
olasılıklarıyla karşılaştırır.

## Komutlar

| İş | Komut |
| --- | --- |
| Çalıştır | `ruby yenilik.rb` |
| Anahtarsız demo (gerçek model değil) | `ruby yenilik.rb --demo` |
| LLM hız ölçümü olmadan | `ruby yenilik.rb --llm-yok` |
| Testler | `rake test` |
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
