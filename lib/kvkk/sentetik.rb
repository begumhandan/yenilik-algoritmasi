# frozen_string_literal: true

require "date"
require_relative "veri"

module Kvkk
  # Sentetik müşteri evreni. Her müşterinin kategori tercihi yaşına, cinsiyetine,
  # ilçesine ve kişisel zevkine bağlıdır. Geçmiş alışverişler ve "bir sonraki
  # alışveriş" (gizli hedef) aynı tercih dağılımından çekilir.
  #
  # Rastgelelik YALNIZCA veri üretimindedir (tohumlu, tekrarlanabilir). Kararların
  # olasılıkları her zaman karar modelinden gelir.
  module Sentetik
    Evren = Data.define(:satirlar, :hedefler, :tohum)

    SUTUNLAR = %w[musteri_no ad_soyad tc_kimlik_no e_posta telefon dogum_tarihi cinsiyet
                  posta_kodu ilce il satin_alma_gecmisi toplam_harcama_tl].freeze
    REFERANS_TARIH = Date.new(2026, 12, 14)

    # Tercih modelinin ağırlıkları (gerçek dünyayı temsil eden gizli "doğa").
    YAS_ETKISI = 2.2
    YAS_GENISLIGI = 6.0
    CINSIYET_ETKISI = 0.9
    ILCE_ETKISI = 1.8
    KISISEL_ETKI = 0.8

    module_function

    def uret(adet:, tohum:)
      rng = Random.new(tohum)
      evren = Veri.evren
      kategoriler = evren.fetch(:kategoriler)
      ilce_sicak = ilce_sicak_kategorileri(evren.fetch(:iller), kategoriler, rng)

      satirlar = []
      hedefler = []
      adet.times do |i|
        yas = rng.rand(18..75)
        cinsiyet = rng.rand < 0.5 ? "K" : "E"
        il = evren.fetch(:iller).sample(random: rng)
        ilce = il.ilceler.sample(random: rng)
        olasiliklar = tercih_dagilimi(yas:, cinsiyet:, sicak: ilce_sicak.fetch(ilce), kategoriler:, rng:)

        gecmis = Array.new(rng.rand(2..5)) { cek(olasiliklar, rng) }
        hedefler << cek(olasiliklar, rng)
        satirlar << satir(i, yas:, cinsiyet:, il:, ilce:, gecmis:, evren:, rng:)
      end

      Evren.new(satirlar: satirlar.freeze, hedefler: hedefler.freeze, tohum:)
    end

    # Her ilçenin "moda olan" 2 kategorisi (yerel etki).
    def ilce_sicak_kategorileri(iller, kategoriler, rng)
      iller.flat_map(&:ilceler).to_h { |ilce| [ilce, kategoriler.sample(2, random: rng).map(&:anahtar)] }
    end

    def tercih_dagilimi(yas:, cinsiyet:, sicak:, kategoriler:, rng:)
      isaret = cinsiyet == "E" ? 1.0 : -1.0
      faydalar = kategoriler.to_h do |k|
        fayda = YAS_ETKISI * Math.exp(-((yas - k.yas_merkezi)**2) / (2 * (YAS_GENISLIGI**2))) +
                CINSIYET_ETKISI * isaret * k.cinsiyet_egilimi +
                (sicak.include?(k.anahtar) ? ILCE_ETKISI : 0.0) +
                KISISEL_ETKI * normal(rng)
        [k.anahtar, fayda]
      end
      ustler = faydalar.transform_values { |f| Math.exp(f) }
      toplam = ustler.values.sum
      ustler.transform_values { |deger| deger / toplam }
    end

    def cek(olasiliklar, rng)
      esik = rng.rand
      birikim = 0.0
      olasiliklar.each do |anahtar, olasilik|
        birikim += olasilik
        return anahtar if esik <= birikim
      end
      olasiliklar.keys.last
    end

    def satir(indeks, yas:, cinsiyet:, il:, ilce:, gecmis:, evren:, rng:)
      ad = "#{evren.fetch(:adlar).sample(random: rng)} #{evren.fetch(:soyadlar).sample(random: rng)}"
      dogum = REFERANS_TARIH << (yas * 12)
      dogum -= rng.rand(0..364)
      ilce_sirasi = il.ilceler.index(ilce)

      {
        "musteri_no" => format("M%06d", indeks + 1),
        "ad_soyad" => ad,
        "tc_kimlik_no" => gecersiz_tc(rng),
        "e_posta" => "#{eposta_parcasi(ad)}#{indeks + 1}@ornek.test",
        "telefon" => format("0500 %03d %02d %02d", rng.rand(1000), rng.rand(100), rng.rand(100)),
        "dogum_tarihi" => dogum.strftime("%d.%m.%Y"),
        "cinsiyet" => cinsiyet,
        "posta_kodu" => format("%s%d%02d", il.plaka, ilce_sirasi + 1, rng.rand(100)),
        "ilce" => ilce,
        "il" => il.ad,
        "satin_alma_gecmisi" => gecmis.join(";"),
        "toplam_harcama_tl" => (gecmis.size * rng.rand(150..900)).to_s
      }.freeze
    end

    # Bilerek GEÇERSİZ (son hane yanlış) 11 haneli numara: gerçek bir kişiye denk gelmez.
    def gecersiz_tc(rng)
      haneler = [rng.rand(1..9)] + Array.new(8) { rng.rand(10) }
      tekler = haneler.values_at(0, 2, 4, 6, 8).sum
      ciftler = haneler.values_at(1, 3, 5, 7).sum
      onuncu = ((tekler * 7) - ciftler) % 10
      on_birinci = (haneler.sum + onuncu) % 10
      (haneler + [onuncu, (on_birinci + 1) % 10]).join
    end

    def eposta_parcasi(ad)
      ad.downcase(:turkic).tr("çğıöşü", "cgiosu").split.join(".")
    end

    # Box-Muller ile standart normal.
    def normal(rng)
      Math.sqrt(-2 * Math.log(1 - rng.rand)) * Math.cos(2 * Math::PI * rng.rand)
    end

    def yas(dogum_tarihi)
      gun, ay, yil = dogum_tarihi.split(".").map { |parca| Integer(parca, 10) }
      dogum = Date.new(yil, ay, gun)
      yas = REFERANS_TARIH.year - dogum.year
      yas -= 1 if (REFERANS_TARIH.month * 100) + REFERANS_TARIH.day < (dogum.month * 100) + dogum.day
      yas
    end
  end
end
