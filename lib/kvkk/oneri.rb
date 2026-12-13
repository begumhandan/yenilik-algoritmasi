# frozen_string_literal: true

require_relative "sentetik"
require_relative "maskeleyici"

module Kvkk
  # Kişiselleştirme motoru: yalnızca YAYIMLANAN (maskelenmiş) veriyi görür.
  # Her müşteri için ilk 3 kategoriyi önerir; isabet = gizli "sonraki alışveriş"
  # bu 3 kategori içinde mi?
  #
  # Puan(kategori) = geçmiş payı + yaş grubu eğilimi + konum eğilimi + cinsiyet eğilimi
  # Bir özellik yayımlanmamışsa (silindi / gizlendi / takma ad) o terim genel dağılıma düşer.
  module Oneri
    ILK_K = 3
    AGIRLIKLAR = { gecmis: 1.0, yas: 0.7, konum: 0.7, cinsiyet: 0.4 }.freeze
    KATEGORILER = Veri.evren.fetch(:kategoriler).map(&:anahtar).freeze

    module_function

    # Dönüş: isabet oranı (0..1)
    def isabet_orani(yayin, hedefler)
      ozellikler = yayin.satirlar.map { |satir| ozellik_cikar(satir, yayin.islemler) }
      gecmisler = ozellikler.map { |o| o.fetch(:gecmis) }
      genel = dagilim(gecmisler.flatten)
      egilimler = %i[yas konum cinsiyet].to_h do |ad|
        gruplar = ozellikler.each_index.group_by { |i| ozellikler[i].fetch(ad) }
        [ad, gruplar.transform_values { |indeksler| dagilim(indeksler.flat_map { |i| gecmisler[i] }) }]
      end

      isabet = ozellikler.each_with_index.count do |ozellik, i|
        oner(ozellik, egilimler, genel).include?(hedefler.fetch(i))
      end
      isabet.fdiv(hedefler.size)
    end

    def oner(ozellik, egilimler, genel)
      gecmis_payi = dagilim(ozellik.fetch(:gecmis))
      puanlar = KATEGORILER.to_h do |kategori|
        puan = AGIRLIKLAR.fetch(:gecmis) * gecmis_payi.fetch(kategori, 0.0)
        %i[yas konum cinsiyet].each do |ad|
          deger = ozellik.fetch(ad)
          grup = deger.nil? ? genel : egilimler.fetch(ad).fetch(deger) { genel }
          puan += AGIRLIKLAR.fetch(ad) * (grup.fetch(kategori, 0.0) - genel.fetch(kategori, 0.0))
        end
        [kategori, puan]
      end
      puanlar.max_by(ILK_K) { |kategori, puan| [puan, kategori] }.map(&:first)
    end

    # Yayımlanan satırdan, alanın nasıl işlendiğine göre en ince özelliği çıkarır.
    def ozellik_cikar(satir, islemler)
      {
        gecmis: satir.fetch("satin_alma_gecmisi", "").split(";").map(&:to_sym),
        yas: yas_ozelligi(satir["dogum_tarihi"], islemler["dogum_tarihi"]),
        konum: konum_ozelligi(satir, islemler),
        cinsiyet: gorunur(satir["cinsiyet"])
      }
    end

    def yas_ozelligi(deger, islem)
      return nil unless gorunur(deger)

      case islem
      in :ham then "y5:#{(Sentetik.yas(deger) / 5) * 5}"
      in :yas_araligi then "y10:#{deger}"
      else nil
      end
    end

    def konum_ozelligi(satir, islemler)
      ilce = gorunur(satir["ilce"])
      il = gorunur(satir["il"])
      return "ilce:#{ilce}" if ilce && islemler["ilce"] == :ham
      return "il:#{ilce}" if ilce && islemler["ilce"] == :ust_birim_il
      return "il:#{il}" if il

      nil
    end

    def gorunur(deger) = deger.nil? || deger == Maskeleyici::GIZLI ? nil : deger

    def dagilim(kategoriler)
      return {} if kategoriler.empty?

      sayim = kategoriler.tally
      toplam = sayim.values.sum.to_f
      sayim.transform_values { |adet| adet / toplam }
    end
  end
end
