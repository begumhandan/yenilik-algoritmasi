# frozen_string_literal: true

require_relative "katalog"

module Yenilik
  # Altshuller'in çelişki matrisinin yazılım mühendisliği uyarlaması.
  #
  # Satır: iyileştirilmek istenen parametre. Sütun: bu sırada kötüleşen parametre.
  # Hücre: bu çelişkiyi aşmak için önerilen TRIZ ilkeleri.
  #
  # Matris deterministiktir: aynı çelişki her zaman aynı çözüm adaylarını verir.
  # Karar modeli yalnızca bu adaylar arasından seçim yapar, aday üretmez.
  module CeliskiMatrisi
    Hucre = Data.define(:iyilesen, :kotulesen, :ilkeler, :kaynak)

    HUCRELER = {
      [:performans, :bellek] => %i[tembel_yukleme toplu_isleme katmanlama],
      [:performans, :karmasiklik] => %i[onbellekleme tembel_yukleme modulerlestirme],
      [:performans, :guvenilirlik] => %i[onbellekleme yedekleme kademeli_dogrulama],
      [:performans, :maliyet] => %i[onbellekleme toplu_isleme tembel_yukleme],
      [:performans, :bakim] => %i[soyutlama katmanlama onbellekleme],
      [:bellek, :performans] => %i[tembel_yukleme onbellekleme toplu_isleme],
      [:guvenilirlik, :performans] => %i[asenkron_kuyruk yedekleme onbellekleme],
      [:guvenilirlik, :teslim_hizi] => %i[otomasyon kademeli_dogrulama kopya_ortam],
      [:guvenilirlik, :maliyet] => %i[kademeli_dogrulama kopya_ortam yedekleme],
      [:guvenlik, :performans] => %i[katmanlama onbellekleme asenkron_kuyruk],
      [:guvenlik, :teslim_hizi] => %i[otomasyon soyutlama kademeli_dogrulama],
      [:guvenlik, :karmasiklik] => %i[soyutlama katmanlama modulerlestirme],
      [:bakim, :performans] => %i[modulerlestirme onbellekleme soyutlama],
      [:bakim, :teslim_hizi] => %i[otomasyon modulerlestirme kademeli_dogrulama],
      [:teslim_hizi, :guvenilirlik] => %i[kademeli_dogrulama otomasyon dinamik_yapilandirma],
      [:teslim_hizi, :teknik_hakimiyet] => %i[kademeli_dogrulama otomasyon modulerlestirme],
      [:teslim_hizi, :bagimlilik] => %i[soyutlama modulerlestirme kopya_ortam],
      [:teslim_hizi, :guvenlik] => %i[otomasyon kademeli_dogrulama katmanlama],
      [:olceklenebilirlik, :karmasiklik] => %i[asenkron_kuyruk modulerlestirme dinamik_yapilandirma],
      [:olceklenebilirlik, :maliyet] => %i[tembel_yukleme toplu_isleme dinamik_yapilandirma],
      [:olceklenebilirlik, :guvenilirlik] => %i[yedekleme asenkron_kuyruk kademeli_dogrulama],
      [:bagimlilik, :teslim_hizi] => %i[soyutlama kopya_ortam modulerlestirme],
      [:bagimlilik, :bakim] => %i[soyutlama modulerlestirme tersine_cevirme],
      [:karmasiklik, :performans] => %i[modulerlestirme soyutlama onbellekleme],
      [:karmasiklik, :olceklenebilirlik] => %i[modulerlestirme tersine_cevirme asenkron_kuyruk],
      [:teknik_hakimiyet, :teslim_hizi] => %i[kademeli_dogrulama otomasyon toplu_isleme],
      [:teknik_hakimiyet, :maliyet] => %i[otomasyon kademeli_dogrulama tersine_cevirme],
      [:maliyet, :performans] => %i[onbellekleme toplu_isleme tembel_yukleme],
      [:maliyet, :guvenilirlik] => %i[kademeli_dogrulama yedekleme dinamik_yapilandirma],
      [:maliyet, :olceklenebilirlik] => %i[dinamik_yapilandirma asenkron_kuyruk tembel_yukleme]
    }.freeze

    # Matriste hücresi olmayan çelişkiler için, iyileşen parametreye göre
    # genel geçer ilkeler. Böylece hiçbir çelişki çözümsüz kalmaz.
    VARSAYILAN = {
      performans: %i[onbellekleme paralellestirme asenkron_kuyruk],
      bellek: %i[tembel_yukleme toplu_isleme katmanlama],
      guvenilirlik: %i[yedekleme kademeli_dogrulama otomasyon],
      guvenlik: %i[katmanlama soyutlama otomasyon],
      bakim: %i[modulerlestirme soyutlama otomasyon],
      teslim_hizi: %i[otomasyon kademeli_dogrulama modulerlestirme],
      olceklenebilirlik: %i[paralellestirme asenkron_kuyruk dinamik_yapilandirma],
      bagimlilik: %i[soyutlama kopya_ortam modulerlestirme],
      karmasiklik: %i[modulerlestirme soyutlama tersine_cevirme],
      teknik_hakimiyet: %i[kademeli_dogrulama otomasyon modulerlestirme],
      maliyet: %i[toplu_isleme tembel_yukleme dinamik_yapilandirma]
    }.freeze

    # Hücreler bu listedeki ilk eksik ilkeyle 4 adaya tamamlanır; böylece
    # kullanıcı her zaman 4 aday + "diğer" görür.
    TAMAMLAYICI = %i[paralellestirme asenkron_kuyruk modulerlestirme otomasyon].freeze
    ADAY_SAYISI = 4

    module_function

    # kotulesen :diger olabilir (kullanıcı listede olmayan bir yan etki gördü);
    # bu durumda iyileşen parametrenin varsayılan ilkeleri kullanılır.
    def hucre(iyilesen, kotulesen)
      raise ArgumentError, "İyileştirilecek problem 'diğer' olamaz" if iyilesen == :diger

      Katalog.problem(iyilesen)
      Katalog.problem(kotulesen)
      raise ArgumentError, "Bir parametre kendisiyle çelişemez: #{iyilesen}" if iyilesen == kotulesen

      ilkeler, kaynak =
        if HUCRELER.key?([iyilesen, kotulesen])
          [HUCRELER.fetch([iyilesen, kotulesen]), :matris]
        else
          [VARSAYILAN.fetch(iyilesen), :varsayilan]
        end

      Hucre.new(iyilesen:, kotulesen:, ilkeler: tamamla(ilkeler), kaynak:)
    end

    def cozum_adaylari(iyilesen, kotulesen)
      hucre(iyilesen, kotulesen).ilkeler.map { |anahtar| Katalog.ilke(anahtar) }
    end

    def tamamla(ilkeler)
      eksikler = TAMAMLAYICI.reject { |ilke| ilkeler.include?(ilke) }
      (ilkeler + eksikler).first(ADAY_SAYISI)
    end
  end
end
