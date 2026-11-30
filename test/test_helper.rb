# frozen_string_literal: true

require "minitest/autorun"
require "stringio"
require_relative "../lib/yenilik"

# Ağa çıkmayan sahte karar istemcisi. Her çağrıda, verilen seçeneklerden
# blokla bir KararSonucu üretir ve çağrıları kaydeder.
class SahteIstemci
  Cagri = Data.define(:durum_metni, :talimat, :secenekler)

  attr_reader :cagrilar

  def initialize(&uretici)
    @uretici = uretici || ->(secenekler) { SahteIstemci.ilkini_sec(secenekler) }
    @cagrilar = []
    @kilit = Mutex.new
  end

  def saglayici_adi = "Sahte (test)"

  def karar_ver(durum_metni:, talimat:, secenekler:)
    @kilit.synchronize { @cagrilar << Cagri.new(durum_metni:, talimat:, secenekler:) }
    @uretici.call(secenekler)
  end

  def self.ilkini_sec(secenekler)
    gercekler = secenekler.reject { |s| s.anahtar == :diger }
    olasiliklar = { gercekler[0].anahtar => 0.8, gercekler[1].anahtar => 0.15, diger: 0.05 }
    Yenilik::KararSonucu.olustur(secim: gercekler[0].anahtar, olasiliklar:, guven: 0.8,
                                 sure_ms: 120, saglayici: "Sahte (test)")
  end
end

module TestYardimcilari
  def sonuc(secim, olasiliklar, sure_ms: 200)
    Yenilik::KararSonucu.olustur(secim:, olasiliklar:, guven: olasiliklar.fetch(secim),
                                 sure_ms:, saglayici: "Sahte (test)")
  end

  def sessiz_ekran
    Yenilik::Ekran.new(cikis: StringIO.new, renkli: false)
  end
end
