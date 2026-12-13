# frozen_string_literal: true

require_relative "veri"
require_relative "maskeleyici"

module Kvkk
  # Yeniden tanınabilirlik testi (bağlantı saldırısı).
  #
  # Saldırganın elinde, müşterilerin bir kısmına ait sızmış bir liste var
  # (ad, TC, e-posta, telefon, doğum tarihi, cinsiyet, posta kodu, ilçe, il).
  # Yayımlanan veride, saldırganın KENDİSİNİN DE HESAPLAYABİLDİĞİ alanlarla
  # eşleştirme yapar. Takma ad (HMAC) gizli anahtar gerektirdiği için kullanılamaz.
  # Tek aday kalır ve bu aday gerçekten o kişiyse: kişi yeniden tanınmıştır.
  #
  # Muhafazakâr ölçüm: gizlenmiş (*) satırları saldırgan "aday değil" sayar, yani
  # tek eşleşen görünür satırı gözü kapalı tahmin eder. Bu, saldırganı GÜÇLÜ kabul eder.
  module Saldiri
    HEDEF_ORANI = 0.2

    module_function

    # Dönüş: yeniden tanınma oranı (0..1)
    def yeniden_tanima_orani(ham_satirlar, yayin, tohum:)
      kullanilir = kullanilabilir_alanlar(yayin.islemler)
      return 0.0 if kullanilir.empty?

      rng = Random.new(tohum + 7919)
      hedefler = ham_satirlar.each_index.to_a.sample((ham_satirlar.size * HEDEF_ORANI).ceil, random: rng)

      indeks = Hash.new { |hash, anahtar| hash[anahtar] = [] }
      yayin.satirlar.each_with_index do |satir, i|
        degerler = satir.values_at(*kullanilir)
        indeks[degerler] << i unless degerler.include?(Maskeleyici::GIZLI)
      end

      taninan = hedefler.count do |hedef|
        anahtar = kullanilir.map { |alan| saldirgan_degeri(ham_satirlar.fetch(hedef), alan, yayin.islemler.fetch(alan)) }
        indeks.fetch(anahtar, []) == [hedef]
      end
      taninan.fdiv(hedefler.size)
    end

    def kullanilabilir_alanlar(islemler)
      Veri.maskeleme.fetch(:saldirgan_bilgisi).select do |alan|
        Maskeleyici::KAMUSAL_ISLEMLER.include?(islemler[alan])
      end
    end

    # Saldırgan, yayımlayanın kamusal dönüşümünü kendi listesine aynen uygular.
    def saldirgan_degeri(ham_satir, alan, islem)
      deger = ham_satir.fetch(alan)
      case islem
      in :ham | :ham_kalir then deger
      in :yas_araligi then Maskeleyici.yas_araligi(deger)
      in :onek_2 then "#{deger[0, 2]}xxx"
      in :ust_birim_il then ham_satir.fetch("il")
      end
    end
  end
end
