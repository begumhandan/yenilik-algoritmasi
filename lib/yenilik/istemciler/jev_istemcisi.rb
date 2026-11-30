# frozen_string_literal: true

require_relative "decision_istemcisi"

module Yenilik
  module Istemciler
    # TypeSafe Jev, OpenRouter Decisions API üzerinden.
    # POST https://openrouter.ai/api/alpha/decisions
    class JevIstemcisi < DecisionIstemcisi
      VARSAYILAN_URL = "https://openrouter.ai/api/alpha/decisions"
      VARSAYILAN_MODEL = "typesafe/jev-1.14"

      def saglayici_adi = "TypeSafe Jev (#{model})"

      private

      # OpenRouter/Jev bağlam alanına "state" der.
      def istek_govdesi(durum_metni:, sorular:)
        { "model" => model, "state" => durum_metni, "questions" => sorular }
      end

      def basliklar
        {
          "Authorization" => "Bearer #{@api_anahtari}",
          "X-Title" => "Yenilik Algoritmasi (YZM379)"
        }
      end
    end
  end
end
