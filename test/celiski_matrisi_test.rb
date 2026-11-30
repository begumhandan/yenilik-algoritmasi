# frozen_string_literal: true

require_relative "test_helper"

class CeliskiMatrisiTest < Minitest::Test
  M = Yenilik::CeliskiMatrisi
  K = Yenilik::Katalog

  def test_bilinen_hucre_matristen_gelir
    hucre = M.hucre(:performans, :bellek)

    assert_equal :matris, hucre.kaynak
    assert_equal %i[tembel_yukleme toplu_isleme katmanlama paralellestirme], hucre.ilkeler
  end

  def test_matriste_olmayan_celiski_varsayilan_ilkelere_duser
    refute M::HUCRELER.key?(%i[bagimlilik guvenilirlik])

    hucre = M.hucre(:bagimlilik, :guvenilirlik)

    assert_equal :varsayilan, hucre.kaynak
    assert_equal M::VARSAYILAN.fetch(:bagimlilik), hucre.ilkeler.first(3)
  end

  def test_her_celiski_cifti_dort_farkli_gecerli_aday_verir
    anahtarlar = K::PROBLEMLER.map(&:anahtar)

    anahtarlar.product(anahtarlar).reject { |a, b| a == b }.each do |iyilesen, kotulesen|
      adaylar = M.cozum_adaylari(iyilesen, kotulesen)

      assert_equal 4, adaylar.size, "#{iyilesen} × #{kotulesen}"
      assert_equal adaylar.uniq, adaylar, "#{iyilesen} × #{kotulesen} tekrar içeriyor"
      adaylar.each { |aday| assert_kind_of K::Secenek, aday }
    end
  end

  def test_matristeki_tum_anahtarlar_katalogda_tanimli
    M::HUCRELER.each do |(iyilesen, kotulesen), ilkeler|
      K.problem(iyilesen)
      K.problem(kotulesen)
      ilkeler.each { |ilke| K.ilke(ilke) }
    end
    M::VARSAYILAN.each_value { |ilkeler| ilkeler.each { |ilke| K.ilke(ilke) } }

    assert_equal K::PROBLEMLER.map(&:anahtar).sort, M::VARSAYILAN.keys.sort
  end

  def test_bozulan_parametre_diger_ise_varsayilan_kullanilir
    hucre = M.hucre(:performans, :diger)

    assert_equal :varsayilan, hucre.kaynak
    assert_includes hucre.ilkeler, :onbellekleme
  end

  def test_parametre_kendisiyle_celisemez
    assert_raises(ArgumentError) { M.hucre(:bellek, :bellek) }
  end

  def test_iyilesen_diger_olamaz
    assert_raises(ArgumentError) { M.hucre(:diger, :bellek) }
  end

  def test_bilinmeyen_anahtar_sessizce_gecmez
    assert_raises(KeyError) { M.hucre(:uydurma, :bellek) }
  end

  def test_matris_deterministik
    assert_equal M.cozum_adaylari(:maliyet, :performans), M.cozum_adaylari(:maliyet, :performans)
  end

  def test_katalog_anahtarlari_benzersiz_ve_sembol
    [K::PROBLEMLER, K::ILKELER].each do |liste|
      anahtarlar = liste.map(&:anahtar)

      assert_equal anahtarlar.uniq, anahtarlar
      assert(anahtarlar.all?(Symbol))
    end
  end
end
