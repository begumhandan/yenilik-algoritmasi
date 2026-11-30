# frozen_string_literal: true

require_relative "../karar_sonucu"

module Yenilik
  module Istemciler
    # Çevrimdışı DEMO istemcisi — gerçek bir karar modeli DEĞİLDİR.
    #
    # Yalnızca `ruby yenilik.rb --demo` ile, API anahtarı olmadan arayüzü
    # denemek için vardır. Rastgelelik içermez: seçeneklerin açıklamasındaki
    # kelime köklerinin bağlam metninde geçme sayısına göre deterministik bir
    # dağılım üretir. Karnede açıkça "demo" olarak etiketlenir.
    class DemoIstemcisi
      KOK_UZUNLUGU = 5
      SICAKLIK = 1.5

      def saglayici_adi = "DEMO (çevrimdışı sezgisel, gerçek model değil)"

      def karar_ver(durum_metni:, talimat:, secenekler:) # rubocop:disable Lint/UnusedMethodArgument
        baslangic = Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond)
        baglam = kokler(durum_metni)

        puanlar = secenekler.to_h do |secenek|
          puan = secenek.anahtar == :diger ? 0.5 : (kokler("#{secenek.ad} #{secenek.aciklama}") & baglam).size
          [secenek.anahtar, puan.to_f]
        end
        olasiliklar = softmax(puanlar)
        secim, guven = olasiliklar.max_by { |anahtar, olasilik| [olasilik, -secenekler.index { |s| s.anahtar == anahtar }] }

        sure_ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond) - baslangic).round
        KararSonucu.olustur(secim:, olasiliklar:, guven:, sure_ms:, saglayici: saglayici_adi)
      end

      private

      def kokler(metin)
        metin.downcase(:turkic).scan(/[[:alpha:]]+/).select { |kelime| kelime.length >= 4 }
             .map { |kelime| kelime[0, KOK_UZUNLUGU] }.uniq
      end

      def softmax(puanlar)
        ustler = puanlar.transform_values { |puan| Math.exp(puan * SICAKLIK) }
        toplam = ustler.values.sum
        ustler.transform_values { |deger| (deger / toplam).round(4) }
      end
    end
  end
end
