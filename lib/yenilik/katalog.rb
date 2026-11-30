# frozen_string_literal: true

module Yenilik
  # Altshuller'in 39 mühendislik parametresinin ve 40 yenilik ilkesinin
  # yazılım mühendisliğine uyarlanmış, sabit (kapalı) seçenek kümesi.
  #
  # Anahtarlar Symbol'dür (alan modeli); API sınırında String'e çevrilir.
  module Katalog
    Secenek = Data.define(:anahtar, :ad, :aciklama, :triz)

    # "Hiçbiri / diğer" — fail-closed davranışının dayandığı catch-all seçenek.
    DIGER = Secenek.new(
      anahtar: :diger,
      ad: "Diğer / hiçbiri",
      aciklama: "Yukarıdaki seçeneklerin hiçbiri bu duruma uymuyor.",
      triz: nil
    )

    # Yazılıma uyarlanmış mühendislik parametreleri (TRIZ 39 parametresinden).
    PROBLEMLER = [
      Secenek.new(anahtar: :performans, ad: "Performans / yanıt süresi",
                  aciklama: "Uygulamanın yavaş olması, gecikme, düşük işlem hızı.",
                  triz: "9 · Hız"),
      Secenek.new(anahtar: :bellek, ad: "Bellek ve kaynak tüketimi",
                  aciklama: "RAM, CPU, disk veya ağ kaynaklarının fazla tüketilmesi.",
                  triz: "26 · Madde miktarı"),
      Secenek.new(anahtar: :guvenilirlik, ad: "Güvenilirlik / hata oranı",
                  aciklama: "Çökmeler, hatalı sonuçlar, kesintiler, kararsız davranış.",
                  triz: "27 · Güvenilirlik"),
      Secenek.new(anahtar: :guvenlik, ad: "Güvenlik",
                  aciklama: "Yetkisiz erişim, veri sızıntısı, zafiyetler, gizli anahtar yönetimi.",
                  triz: "30 · Nesneye etki eden zararlı faktörler"),
      Secenek.new(anahtar: :bakim, ad: "Bakım kolaylığı / okunabilirlik",
                  aciklama: "Kodun anlaşılması, değiştirilmesi ve düzeltilmesinin zor olması.",
                  triz: "34 · Onarım kolaylığı"),
      Secenek.new(anahtar: :teslim_hizi, ad: "Geliştirme ve teslim hızı",
                  aciklama: "Yeni özelliklerin geç çıkması, uzun geliştirme döngüleri.",
                  triz: "39 · Verimlilik"),
      Secenek.new(anahtar: :olceklenebilirlik, ad: "Ölçeklenebilirlik",
                  aciklama: "Kullanıcı veya veri hacmi arttığında sistemin dayanamaması.",
                  triz: "35 · Uyarlanabilirlik"),
      Secenek.new(anahtar: :bagimlilik, ad: "Dışa bağımlılık",
                  aciklama: "Üçüncü parti kütüphane, servis veya sağlayıcılara bağımlılık riski.",
                  triz: "24 · Bilgi kaybı"),
      Secenek.new(anahtar: :karmasiklik, ad: "Sistem karmaşıklığı",
                  aciklama: "Çok fazla bileşen, katman ve etkileşim; sistemin bütünüyle anlaşılamaması.",
                  triz: "36 · Cihazın karmaşıklığı"),
      Secenek.new(anahtar: :teknik_hakimiyet, ad: "Kod inceleme / teknik hakimiyet",
                  aciklama: "Üretilen kodun okunamaması, incelemenin darboğaz olması, ekibin kodu anlamaması.",
                  triz: "37 · Kontrol ve ölçüm zorluğu"),
      Secenek.new(anahtar: :maliyet, ad: "Altyapı ve işletim maliyeti",
                  aciklama: "Sunucu, bulut, lisans veya token maliyetlerinin yüksek olması.",
                  triz: "22 · Enerji kaybı")
    ].freeze

    # Yazılıma uyarlanmış TRIZ yenilik ilkeleri (40 ilkenin alt kümesi).
    ILKELER = [
      Secenek.new(anahtar: :onbellekleme, ad: "Önbellekleme / ön hesaplama",
                  aciklama: "Sonucu ihtiyaçtan önce hesapla veya sakla (cache, memoization).",
                  triz: "10 · Ön eylem"),
      Secenek.new(anahtar: :paralellestirme, ad: "Paralelleştirme",
                  aciklama: "İşi eşzamanlı parçalara böl (thread, worker, map-reduce).",
                  triz: "1 · Bölümleme"),
      Secenek.new(anahtar: :asenkron_kuyruk, ad: "Asenkron kuyruk",
                  aciklama: "Ağır işi arka plana al; kuyruk ve işçilerle sonradan işle.",
                  triz: "20 · Faydalı eylemin sürekliliği"),
      Secenek.new(anahtar: :modulerlestirme, ad: "Modülerleştirme / ayrıştırma",
                  aciklama: "Sorumlulukları ayrı modül veya servislere çıkar.",
                  triz: "2 · Ayırma"),
      Secenek.new(anahtar: :soyutlama, ad: "Soyutlama katmanı (adapter/facade)",
                  aciklama: "Dış bağımlılığın önüne kendi arayüzünü koy; değişimi tek yerde tut.",
                  triz: "24 · Aracı"),
      Secenek.new(anahtar: :kademeli_dogrulama, ad: "Kademeli doğrulama / canary",
                  aciklama: "Değişikliği önce küçük bir dilimde, otomatik kontrollerle doğrula.",
                  triz: "16 · Kısmi veya aşırı eylem"),
      Secenek.new(anahtar: :yedekleme, ad: "Önceden yastık (retry, circuit breaker, fallback)",
                  aciklama: "Hata olmadan önce geri dönüş yolu ve devre kesici hazırla.",
                  triz: "11 · Önceden yastıklama"),
      Secenek.new(anahtar: :otomasyon, ad: "Kendi kendine hizmet (CI, otomatik test, lint)",
                  aciklama: "Tekrarlayan kontrolü insandan alıp otomatik boru hattına ver.",
                  triz: "25 · Kendi kendine hizmet"),
      Secenek.new(anahtar: :toplu_isleme, ad: "Toplu işleme (batching)",
                  aciklama: "Küçük işleri birleştirip tek seferde işle.",
                  triz: "5 · Birleştirme"),
      Secenek.new(anahtar: :dinamik_yapilandirma, ad: "Dinamik yapılandırma / feature flag",
                  aciklama: "Davranışı kod değiştirmeden, çalışırken ayarlanabilir yap.",
                  triz: "15 · Dinamiklik"),
      Secenek.new(anahtar: :tembel_yukleme, ad: "Tembel yükleme / gerektiğinde işleme",
                  aciklama: "Kaynağı yalnızca gerçekten gerektiğinde yükle veya hesapla.",
                  triz: "21 · Hızla geçme"),
      Secenek.new(anahtar: :kopya_ortam, ad: "Ucuz kopya (mock, replica, geçici ortam)",
                  aciklama: "Pahalı gerçek sistem yerine ucuz kopyasıyla çalış veya test et.",
                  triz: "26 · Kopyalama"),
      Secenek.new(anahtar: :katmanlama, ad: "İç içe katmanlama",
                  aciklama: "Sorumlulukları iç içe katmanlara yerleştir (çok seviyeli cache, savunma katmanları).",
                  triz: "7 · İç içe yerleştirme"),
      Secenek.new(anahtar: :tersine_cevirme, ad: "Tersine çevirme (push yerine pull, IoC)",
                  aciklama: "Akışın yönünü veya kontrolün sahibini tersine çevir.",
                  triz: "13 · Tersine çevirme")
    ].freeze

    module_function

    def problem(anahtar)
      bul(PROBLEMLER, anahtar)
    end

    def ilke(anahtar)
      bul(ILKELER, anahtar)
    end

    def bul(liste, anahtar)
      return DIGER if anahtar == :diger

      liste.find { |secenek| secenek.anahtar == anahtar } ||
        raise(KeyError, "Katalogda olmayan anahtar: #{anahtar.inspect}")
    end
  end
end
