# frozen_string_literal: true

module Yenilik
  # Bir karar modelinin tek bir "choice" sorusuna verdiği yanıt.
  #
  # durum:
  #   :tamam        -> model güvenle bir seçenek seçti
  #   :dusuk_guven  -> model bir seçenek seçti ama güveni eşiğin altında (puanlanır, uyarılır)
  #   :belirsiz     -> model "diğer"i seçti: seçeneklerin hiçbiri uymuyor (fail-closed, puanlanmaz)
  #   :yanitsiz  -> ağ hatası, reddetme, eksik/beklenmeyen yanıt (asla "olumsuz karar" sayılmaz)
  class KararSonucu < Data.define(:durum, :secim, :olasiliklar, :guven, :sure_ms, :saglayici, :mesaj)
    # 11 seçenekli bir soruda kalibreli bir modelin en güçlü seçeneğe %35'in
    # altında olasılık vermesi, seçenekler arasında gerçek bir kararsızlık demektir.
    GUVEN_ESIGI = 0.35

    # "Hiçbiri / diğer" anlamına gelen seçenek anahtarları.
    HICBIRI = %i[diger hicbiri].freeze

    def self.yanitsiz(saglayici:, mesaj:, sure_ms: nil)
      new(durum: :yanitsiz, secim: nil, olasiliklar: {}, guven: nil,
          sure_ms:, saglayici:, mesaj:)
    end

    # Ham olasılıklardan durumu (tamam/belirsiz) hesaplayarak sonuç üretir.
    def self.olustur(secim:, olasiliklar:, guven:, sure_ms:, saglayici:)
      durum = if HICBIRI.include?(secim) then :belirsiz
              elsif guven.to_f < GUVEN_ESIGI then :dusuk_guven
              else :tamam
              end
      mesaj =
        case durum
        when :belirsiz then "Model seçeneklerin hiçbirini uygun bulmadı (Hiçbiri)."
        when :dusuk_guven then "Modelin güveni düşük (%#{(guven.to_f * 100).round})."
        end
      new(durum:, secim:, olasiliklar:, guven:, sure_ms:, saglayici:, mesaj:)
    end

    def yanitli? = durum != :yanitsiz

    def olasilik(anahtar) = olasiliklar.fetch(anahtar, 0.0)

    # [[anahtar, olasılık], ...] — en güçlüden en zayıfa.
    def siralama
      olasiliklar.sort_by { |anahtar, olasilik| [-olasilik, anahtar.to_s] }
    end

    # Bir seçeneğin modelin sıralamasındaki yeri (1 = en güçlü). Yoksa nil.
    def sira(anahtar)
      indeks = siralama.index { |(aday, _)| aday == anahtar }
      indeks && indeks + 1
    end

    def ikinci_guclu = siralama[1]
  end
end
