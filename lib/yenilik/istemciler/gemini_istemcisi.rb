# frozen_string_literal: true

require_relative "decision_istemcisi"

module Yenilik
  module Istemciler
    # Google Gemini Decisions API (gemini-decision-1). Ücretsiz katmanı vardır.
    # POST https://generativelanguage.googleapis.com/v1beta/decisions
    class GeminiIstemcisi < DecisionIstemcisi
      VARSAYILAN_URL = "https://generativelanguage.googleapis.com/v1beta/decisions"
      VARSAYILAN_MODEL = "gemini-decision-1"

      def saglayici_adi = "Gemini Decision (#{model})"

      private

      # Gemini bağlam alanına "input" der.
      def istek_govdesi(durum_metni:, sorular:)
        { "model" => model, "input" => durum_metni, "questions" => sorular }
      end

      def basliklar = { "x-goog-api-key" => @api_anahtari }
    end
  end
end
