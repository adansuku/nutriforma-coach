# frozen_string_literal: true

# Public legal pages linked from the web (NUTRI-103).
module LegalHelper
  # Provisional, the same default as the app (mobile/src/features/legal/legal.ts).
  DEFAULT_PRIVACY_POLICY_URL = "https://nutriforma.app/privacy"

  def privacy_policy_url
    ENV["PRIVACY_POLICY_URL"].presence || DEFAULT_PRIVACY_POLICY_URL
  end
end
