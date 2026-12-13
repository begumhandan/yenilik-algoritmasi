# frozen_string_literal: true

require "yaml"

module Kvkk
  # data/ altındaki YAML dosyalarını güvenle (safe_load_file + symbolize_names) yükler.
  module Veri
    KOK = File.expand_path("../../data", __dir__)

    Secenek = Data.define(:anahtar, :ad, :aciklama)
    Kategori = Data.define(:anahtar, :ad, :yas_merkezi, :cinsiyet_egilimi)
    Il = Data.define(:ad, :plaka, :ilceler)

    module_function

    def yukle(ad) = YAML.safe_load_file(File.join(KOK, ad), symbolize_names: true)

    def karar_ayarlari
      @karar_ayarlari ||= begin
        veri = yukle("kvkk_secenekler.yml")
        {
          amac: veri.fetch(:amac),
          soru: veri.fetch(:soru),
          secenekler: veri.fetch(:secenekler).map { |s| Secenek.new(**s, anahtar: s.fetch(:anahtar).to_sym) }.freeze
        }.freeze
      end
    end

    def secenekler = karar_ayarlari.fetch(:secenekler)

    def maskeleme
      @maskeleme ||= begin
        veri = yukle("kvkk_maskeleme.yml")
        {
          stratejiler: veri.fetch(:stratejiler).transform_keys(&:to_s).transform_values(&:to_sym).freeze,
          kisisel_alanlar: veri.fetch(:kisisel_alanlar).freeze,
          saldirgan_bilgisi: veri.fetch(:saldirgan_bilgisi).freeze,
          k_esigi: Integer(veri.fetch(:k_esigi))
        }.freeze
      end
    end

    def evren
      @evren ||= begin
        veri = yukle("kvkk_sentetik.yml")
        {
          kategoriler: veri.fetch(:kategoriler).map { |k| Kategori.new(**k, anahtar: k.fetch(:anahtar).to_sym) }.freeze,
          iller: veri.fetch(:iller).map { |i| Il.new(**i, plaka: i.fetch(:plaka).to_s.rjust(2, "0")) }.freeze,
          adlar: veri.fetch(:adlar).freeze,
          soyadlar: veri.fetch(:soyadlar).freeze
        }.freeze
      end
    end
  end
end
