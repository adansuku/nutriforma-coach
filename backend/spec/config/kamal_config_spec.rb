# frozen_string_literal: true

require "rails_helper"
require "kamal"

# Validates both Kamal configs with Kamal itself. GitHub Actions passes every
# undefined optional secret as an empty string, so the defaults must survive it.
RSpec.describe "Kamal configuration" do
  required = {
    "DEPLOY_HOST" => "192.0.2.10", "APP_HOST" => "api.example.com", "WEB_HOST" => "app.example.com",
    "KAMAL_IMAGE" => "owner/backend", "KAMAL_WEB_IMAGE" => "owner/web", "KAMAL_REGISTRY_USERNAME" => "owner"
  }
  optional = %w[KAMAL_REGISTRY_SERVER MAILER_FROM SMTP_ADDRESS SMTP_PORT RAILS_LOG_LEVEL
                EXPO_PUBLIC_TERMS_URL EXPO_PUBLIC_PRIVACY_URL]

  around do |example|
    previous = ENV.to_h.slice(*required.keys, *optional)
    ENV.update(required)
    example.run
  ensure
    (required.keys + optional).each { |name| ENV[name] = previous[name] }
  end

  def load_config(file)
    Kamal::Configuration.create_from(config_file: Rails.root.join("config", file), version: "test")
  end

  it "bakes the legal URLs into the web build when they are defined" do
    ENV["EXPO_PUBLIC_TERMS_URL"] = "https://example.com/terms"
    ENV["EXPO_PUBLIC_PRIVACY_URL"] = "https://example.com/privacy"

    expect(load_config("deploy.web.yml").builder.args).to eq(
      "EXPO_PUBLIC_API_BASE" => "https://api.example.com",
      "EXPO_PUBLIC_TERMS_URL" => "https://example.com/terms",
      "EXPO_PUBLIC_PRIVACY_URL" => "https://example.com/privacy"
    )
  end

  { "undefined" => nil, "empty" => "" }.each do |label, value|
    context "with the optional variables #{label}" do
      before { optional.each { |name| ENV[name] = value } }

      it "is valid and keeps the defaults in deploy.yml" do
        config = load_config("deploy.yml")
        clear = config.raw_config.env["clear"]

        expect(config.registry.server).to eq("ghcr.io")
        expect(clear).to include("MAILER_FROM" => "Nutriforma <no-reply@nutriforma.app>", "RAILS_LOG_LEVEL" => "info")
        expect(clear["SMTP_PORT"].to_s).to eq("587")
        expect(clear["SMTP_ADDRESS"]).to be_blank
        expect(config.roles.map(&:name)).to contain_exactly("web", "job")
        expect(config.accessories.map(&:name)).to contain_exactly("db", "redis")
      end

      it "is valid and keeps the defaults in deploy.web.yml" do
        config = load_config("deploy.web.yml")

        expect(config.registry.server).to eq("ghcr.io")
        expect(config.builder.args).to eq("EXPO_PUBLIC_API_BASE" => "https://api.example.com")
      end
    end
  end
end
