# frozen_string_literal: true

require_relative "veri"
require_relative "sentetik"
require_relative "maskeleyici"
require_relative "oneri"
require_relative "saldiri"

module Kvkk
  # Çelişkinin iki tarafını aynı sentetik evrenler üzerinde ölçer (eşleştirilmiş koşular):
  #   ↑ kişiselleştirme: öneri isabeti (ilk 3 içinde, %)
  #   ↓ gizlilik:        yeniden tanınma oranı (%) ve ham yayımlanan kişisel alan sayısı (adet)
  module Olcum
    Politika = Data.define(:ad, :kararlar, :kosulda_ayirma)
    Kosu = Data.define(:tohum, :isabet, :yeniden_tanima, :ham_kisisel_alan, :bastirilan_satir, :sure_ms)
    Ozet = Data.define(:politika, :kosular) do
      def ortalama(alan) = kosular.sum(&alan).fdiv(kosular.size)

      def sapma(alan)
        ort = ortalama(alan)
        Math.sqrt(kosular.sum { |k| (k.public_send(alan) - ort)**2 }.fdiv(kosular.size))
      end
    end

    module_function

    def kos(politikalar, kosu_sayisi:, adet:, takma_ad_anahtari:)
      maskeleyici = Maskeleyici.new(takma_ad_anahtari:)
      evrenler = (1..kosu_sayisi).map { |tohum| Sentetik.uret(adet:, tohum:) }

      politikalar.map do |politika|
        kosular = evrenler.map { |evren| tek_kosu(evren, politika, maskeleyici) }
        Ozet.new(politika:, kosular:)
      end
    end

    def tek_kosu(evren, politika, maskeleyici)
      baslangic = Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond)
      yayin = maskeleyici.uygula(evren.satirlar, politika.kararlar, kosulda_ayirma: politika.kosulda_ayirma)
      sure_ms = Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond) - baslangic

      Kosu.new(
        tohum: evren.tohum,
        isabet: Oneri.isabet_orani(yayin, evren.hedefler) * 100,
        yeniden_tanima: Saldiri.yeniden_tanima_orani(evren.satirlar, yayin, tohum: evren.tohum) * 100,
        ham_kisisel_alan: ham_kisisel_alan(yayin.islemler),
        bastirilan_satir: yayin.bastirilan_satir,
        sure_ms:
      )
    end

    def ham_kisisel_alan(islemler)
      Veri.maskeleme.fetch(:kisisel_alanlar).count { |alan| %i[ham ham_kalir].include?(islemler[alan]) }
    end

    # Karşılaştırma için sabit politikalar.
    def ham_politika(alanlar) = Politika.new(ad: "Önce: ham veri", kararlar: alanlar.to_h { |a| [a, :gerekli] },
                                             kosulda_ayirma: false)

    def naif_politika(alanlar)
      kisisel = Veri.maskeleme.fetch(:kisisel_alanlar)
      Politika.new(ad: "Naif KVKK: kişisel alanları sil",
                   kararlar: alanlar.to_h { |a| [a, kisisel.include?(a) ? :sil : :gerekli] }, kosulda_ayirma: false)
    end
  end
end
