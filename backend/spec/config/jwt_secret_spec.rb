# frozen_string_literal: true

require "rails_helper"

# Regression: CI has no master key, so a JWT secret read from the credentials
# was nil and every token-signing request failed with
# "HMAC key expected to be a String".
RSpec.describe "JWT secret" do
  it "is a non-empty string without relying on the encrypted credentials" do
    secret = Warden::JWTAuth.config.secret

    expect(secret).to be_a(String).and be_present
    expect(secret).to eq(ENV.fetch("DEVISE_JWT_SECRET_KEY") { Rails.application.secret_key_base })
  end
end
