# frozen_string_literal: true

require_relative "katalog"
require_relative "karar_sonucu"

module Yenilik
  # Kullanıcının seçimlerini karar modelinin kalibreli olasılıklarıyla karşılaştırır.
  #
  # Puanlama kuralı (olasılık tabanlı sıra cezası):
  #   - Modelin en güçlü seçeneğini seçtiysen         -> 0 ceza
  #   - Modelin k. güçlü seçeneğini seçtiysen (k >= 2) -> k ceza, en fazla 5
  #     (örn. 2. güçlü seçenek -> 2 ceza; ödevdeki örnekle aynı)
  #   - Seçtiğin seçeneğe model hiç olasılık vermediyse -> 5 ceza
  #   - Model yanıt vermediyse veya "diğer" dediyse
  #     -> adım PUANLANMAZ (fail-closed: seçeneklerin hiçbiri uymuyorsa ceza kesilmez)
  #   - Modelin güveni düşükse (< %35) -> adım puanlanır, karnede uyarı verilir
  # Uyum puanı: modelin senin seçimine verdiği olasılık (%).
  module Karne
    MAKS_CEZA = 5

    Adim = Data.define(:ad, :kullanici, :model, :secenekler)

    Satir = Data.define(:ad, :kullanici, :model, :ceza, :uyum, :puanlandi, :not_metni) do
      def model_secimi = model.secim

      def eslesti? = puanlandi && ceza.zero?
    end

    Sonuc = Data.define(:satirlar, :toplam_ceza, :seviye, :rozetler, :uyarilar) do
      def puanlanan_adim_sayisi = satirlar.count(&:puanlandi)

      def ortalama_model_ms
        sureler = satirlar.filter_map { |satir| satir.model.sure_ms }
        sureler.empty? ? nil : (sureler.sum.to_f / sureler.size).round
      end
    end

    # Ahilik geleneğindeki yamak -> çırak -> kalfa -> usta yolu.
    SEVIYELER = [
      [0..0, "Usta"],
      [1..3, "Kalfa"],
      [4..7, "Çırak"],
      [8.., "Yamak"]
    ].freeze

    module_function

    def satir(adim)
      model = adim.model
      ortak = { ad: adim.ad, kullanici: adim.kullanici, model: }

      unless model.yanitli?
        return Satir.new(**ortak, ceza: 0, uyum: nil, puanlandi: false,
                                  not_metni: "Model yanıt vermedi, adım puanlanmadı. (#{model.mesaj})")
      end

      if model.durum == :belirsiz
        return Satir.new(**ortak, ceza: 0, uyum: yuzde(model.olasilik(adim.kullanici)), puanlandi: false,
                                  not_metni: belirsiz_notu(model, adim.kullanici))
      end

      sira = model.sira(adim.kullanici)
      ceza = sira.nil? ? MAKS_CEZA : ceza_hesapla(sira)
      not_metni = satir_cumlesi(adim, model, ceza)
      not_metni += " (Dikkat: model emin değildi, en güçlü seçenek yalnızca %#{yuzde(model.guven)}.)" if model.durum == :dusuk_guven
      Satir.new(**ortak, ceza:, uyum: yuzde(model.olasilik(adim.kullanici)), puanlandi: true, not_metni:)
    end

    def ceza_hesapla(sira) = sira == 1 ? 0 : [sira, MAKS_CEZA].min

    def degerlendir(adimlar)
      satirlar = adimlar.map { |adim| satir(adim) }
      toplam = satirlar.sum(&:ceza)
      uyarilar = satirlar.reject(&:puanlandi).map { |s| "#{s.ad}: #{s.not_metni}" }
      Sonuc.new(satirlar:, toplam_ceza: toplam, seviye: seviye(toplam), rozetler: rozetler(satirlar), uyarilar:)
    end

    def seviye(toplam_ceza)
      SEVIYELER.find { |aralik, _| aralik.cover?(toplam_ceza) }.last
    end

    def rozetler(satirlar)
      puanlanan = satirlar.select(&:puanlandi)
      liste = []
      liste << "Refleks Ortağı (her adımda modelle aynı karar)" if puanlanan.size >= 2 && puanlanan.all?(&:eslesti?)
      liste << "Çelişki Avcısı (bozulan problemi modelle aynı gördün)" if satirlar.any? { |s| s.ad.start_with?("Adım 3a") && s.eslesti? }
      if satirlar.any? { |s| s.model_secimi == :diger && s.kullanici == :diger }
        liste << "Fail-Closed Bekçisi (model gibi sen de 'hiçbiri' dedin)"
      end
      liste
    end

    def satir_cumlesi(adim, model, ceza)
      en_guclu = model.siralama.first
      ikinci = model.ikinci_guclu
      cumle = +"Model %#{yuzde(en_guclu.last)} #{ad(en_guclu.first)} dedi"
      cumle << " (2. güçlü: %#{yuzde(ikinci.last)} #{ad(ikinci.first)})" if ikinci
      cumle << ". Sen #{ad(adim.kullanici)} dedin"
      cumle << (ceza.zero? ? " → tam isabet, 0 ceza." : " → #{ceza} ceza puanı.")
    end

    def belirsiz_notu(model, kullanici)
      if model.secim == :diger
        "Model seçeneklerin hiçbirini uygun bulmadı (%#{yuzde(model.olasilik(:diger))} 'diğer'). " \
          "Niyetini daha somut yazmayı dene. Sen #{ad(kullanici)} dedin; adım puanlanmadı."
      else
        "Model emin değil (en güçlü: %#{yuzde(model.guven)} #{ad(model.secim)}), adım puanlanmadı."
      end
    end

    def ad(anahtar)
      Katalog.problem(anahtar).ad
    rescue KeyError
      Katalog.ilke(anahtar).ad
    end

    def yuzde(olasilik) = (olasilik.to_f * 100).round
  end
end
