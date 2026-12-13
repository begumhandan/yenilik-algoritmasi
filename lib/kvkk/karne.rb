# frozen_string_literal: true

require_relative "karar"

module Kvkk
  # Oyunlaştırma: kullanıcının alan kararlarını modelinkilerle ve ÖLÇÜLEN sonuçlarla karşılaştırır.
  module Karne
    Satir = Data.define(:alan, :kullanici, :model, :ceza, :puanlandi)
    MAKS_CEZA = 4
    KIRMIZI_KART_ESIGI = 5.0 # % yeniden tanınma
    KIRMIZI_KART_CEZASI = 10
    SEVIYELER = [[0..0, "Usta"], [1..6, "Kalfa"], [7..14, "Çırak"], [15.., "Yamak"]].freeze

    module_function

    def satir(alan, kullanici, model)
      if Karar.politika(model) == :karar_yok
        return Satir.new(alan:, kullanici:, model:, ceza: 0, puanlandi: false)
      end

      sira = model.sira(kullanici)
      ceza = if sira == 1 then 0
             elsif sira.nil? then MAKS_CEZA
             else [sira, MAKS_CEZA].min
             end
      Satir.new(alan:, kullanici:, model:, ceza:, puanlandi: true)
    end

    # kullanici_ozeti / model_ozeti: Olcum::Ozet
    def rozetler(satirlar, kullanici_ozeti, model_ozeti)
      liste = []
      puanlanan = satirlar.select(&:puanlandi)
      liste << "Refleks Ortağı: tüm alanlarda modelle aynı karar" if puanlanan.any? && puanlanan.all? { |s| s.ceza.zero? }
      return liste unless kullanici_ozeti

      reid = kullanici_ozeti.ortalama(:yeniden_tanima)
      isabet = kullanici_ozeti.ortalama(:isabet)
      liste << "Veri Minimalisti: yeniden tanınma < %1 ve en fazla 1 ham kişisel alan" if reid < 1 && kullanici_ozeti.ortalama(:ham_kisisel_alan) <= 1
      if model_ozeti && reid < 1 && isabet >= model_ozeti.ortalama(:isabet)
        liste << "Modeli Geçtin: aynı gizlilikte, modelin politikasından daha yüksek isabet"
      end
      liste << "KVKK Kırmızı Kart: yeniden tanınma %#{format('%.1f', reid)} (+#{KIRMIZI_KART_CEZASI} ceza)" if reid >= KIRMIZI_KART_ESIGI
      liste
    end

    def toplam_ceza(satirlar, kullanici_ozeti)
      ceza = satirlar.sum(&:ceza)
      ceza += KIRMIZI_KART_CEZASI if kullanici_ozeti && kullanici_ozeti.ortalama(:yeniden_tanima) >= KIRMIZI_KART_ESIGI
      ceza
    end

    def seviye(ceza) = SEVIYELER.detect { |aralik, _| aralik.cover?(ceza) }.last
  end
end
