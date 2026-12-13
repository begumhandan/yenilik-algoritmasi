# frozen_string_literal: true

require "openssl"
require_relative "veri"
require_relative "sentetik"

module Kvkk
  # TRIZ #24 Aracı: ham CRM verisi ile öneri motoru arasına giren maskeleme katmanı.
  #
  # Her alan için verilen karar (gerekli / maskele / sil / karar_yok) uygulanır:
  #   gerekli   -> değer olduğu gibi kalır
  #   maskele   -> data/kvkk_maskeleme.yml'deki strateji uygulanır (TRIZ #2 Çıkarma + #24 Aracı)
  #   sil       -> alan hiç yayımlanmaz (veri minimizasyonu)
  #   karar_yok -> model "Hiçbiri" dedi veya yanıt vermedi: program cevap UYDURMAZ,
  #                alan yayımlanmaz ve insan kararı bekleyen alan olarak raporlanır
  #
  # kosulda_ayirma: true ise, yarı tanımlayıcıları aynı olan grup k_esigi'nden
  # küçükse YALNIZCA o satırların yarı tanımlayıcıları gizlenir (koşulda ayırma).
  class Maskeleyici
    GIZLI = "*"
    Yayin = Data.define(:satirlar, :islemler, :bastirilan_satir, :bekleyen_alanlar)

    def initialize(takma_ad_anahtari:, ayarlar: Veri.maskeleme)
      @anahtar = takma_ad_anahtari
      @stratejiler = ayarlar.fetch(:stratejiler)
      @yari_tanimlayicilar = ayarlar.fetch(:saldirgan_bilgisi)
      @k_esigi = ayarlar.fetch(:k_esigi)
    end

    # kararlar: { "alan" => :gerekli | :maskele | :sil | :karar_yok }
    def uygula(satirlar, kararlar, kosulda_ayirma: true)
      islemler = kararlar.to_h { |alan, karar| [alan, islem(alan, karar)] }
      yayimlanan = islemler.reject { |_, islem| %i[silindi karar_yok].include?(islem) }.keys

      maskeli = satirlar.map do |satir|
        yayimlanan.to_h { |alan| [alan, donustur(satir, alan, islemler.fetch(alan))] }
      end

      bastirilan = kosulda_ayirma ? kucuk_gruplari_gizle(maskeli, islemler) : 0
      Yayin.new(satirlar: maskeli.map(&:freeze).freeze, islemler: islemler.freeze, bastirilan_satir: bastirilan,
                bekleyen_alanlar: islemler.select { |_, islem| islem == :karar_yok }.keys.freeze)
    end

    def islem(alan, karar)
      case karar
      in :gerekli then :ham
      in :maskele then @stratejiler.fetch(alan) { :takma_ad }
      in :sil then :silindi
      in :karar_yok then :karar_yok
      end
    end

    # satir: ham satır (ilçe -> il gibi üst birim dönüşümleri için gerekir)
    def donustur(satir, alan, islem)
      deger = satir.fetch(alan)
      case islem
      in :ham | :ham_kalir then deger
      in :takma_ad then OpenSSL::HMAC.hexdigest("SHA256", @anahtar, deger)[0, 12]
      in :yas_araligi then self.class.yas_araligi(deger)
      in :onek_2 then "#{deger[0, 2]}xxx"
      in :ust_birim_il then satir.fetch("il")
      in :gizle then GIZLI
      in :kume then deger.split(";").uniq.sort.join(";")
      in :aralik_1000 then self.class.aralik(Integer(deger, 10), 1000)
      end
    end

    def self.yas_araligi(dogum_tarihi)
      alt = (Sentetik.yas(dogum_tarihi) / 10) * 10
      "#{alt}-#{alt + 9}"
    end

    def self.aralik(sayi, genislik)
      alt = (sayi / genislik) * genislik
      "#{alt}-#{alt + genislik - 1}"
    end

    # Saldırganın da hesaplayabileceği (gizli anahtar gerektirmeyen) dönüşümler.
    KAMUSAL_ISLEMLER = %i[ham ham_kalir yas_araligi onek_2 ust_birim_il].freeze

    private

    # Koşulda ayırma (TRIZ): yarı tanımlayıcı kombinasyonu k_esigi'nden az kişide
    # görülen satırlarda yalnızca yarı tanımlayıcılar gizlenir; diğer satırlara dokunulmaz.
    def kucuk_gruplari_gizle(satirlar, islemler)
      gorunen = @yari_tanimlayicilar.select { |alan| KAMUSAL_ISLEMLER.include?(islemler[alan]) }
      return 0 if gorunen.empty?

      gruplar = satirlar.group_by { |satir| satir.values_at(*gorunen) }
      kucukler = gruplar.values.select { |grup| grup.size < @k_esigi }.flatten(1)
      kucukler.each { |satir| gorunen.each { |alan| satir[alan] = GIZLI } }
      kucukler.size
    end
  end
end
