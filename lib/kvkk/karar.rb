# frozen_string_literal: true

require_relative "veri"
require_relative "bicim"

module Kvkk
  # Problemin karar noktası: "Bu müşteri alanı öneri için gerekli mi, maskelenmeli mi, silinmeli mi?"
  # Her alan için karar modeli (Jev / Gemini Decision) ayrı bir Thread'de, paralel çağrılır.
  module Karar
    module_function

    # Dönüş: { "alan" => Thread } — her Thread'in value'su bir Yenilik::KararSonucu'dur.
    def baslat(istemci, satirlar, alanlar)
      ayarlar = Veri.karar_ayarlari
      alanlar.to_h do |alan|
        baglam = Bicim.model_baglami(alan:, degerler: satirlar.map { |s| s.fetch(alan) }, amac: ayarlar.fetch(:amac))
        is_parcacigi = Thread.new do
          istemci.karar_ver(durum_metni: baglam, talimat: ayarlar.fetch(:soru), secenekler: ayarlar.fetch(:secenekler))
        end
        is_parcacigi.report_on_exception = false
        [alan, is_parcacigi]
      end
    end

    # Modelin kararını maskeleyicinin anlayacağı politikaya çevirir.
    # "Hiçbiri" veya yanıt yoksa program cevap UYDURMAZ: :karar_yok (alan yayımlanmaz, insana sorulur).
    def politika(sonuc)
      return :karar_yok unless sonuc.yanitli?
      return :karar_yok if sonuc.durum == :belirsiz

      sonuc.secim
    end
  end
end
