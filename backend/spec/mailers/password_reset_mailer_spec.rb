# frozen_string_literal: true

require "rails_helper"

RSpec.describe PasswordResetMailer do
  let(:user) { create(:user, email: "ana@test.com") }
  let(:web_url) { "" }

  before do
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("APP_WEB_URL", anything).and_return(web_url)
  end

  def reset_mail(token = "abc123")
    described_class.with(user: user, token: token).reset_link
  end

  it "renders html and text parts in Spanish with the link and the expiry" do
    mail = reset_mail

    expect(mail.to).to eq([ "ana@test.com" ])
    expect(mail.subject).to eq("Crea una contraseña nueva")
    expect(mail.html_part.decoded).to include('href="http://localhost:8081/reset-password?token=abc123"', "caduca en 6 horas")
    expect(mail.text_part.decoded).to include("http://localhost:8081/reset-password?token=abc123", "caduca en 6 horas")
  end

  it "renders in English" do
    I18n.with_locale(:en) do
      expect(reset_mail.subject).to eq("Create a new password")
      expect(reset_mail.text_part.decoded).to include("expires in 6 hours")
    end
  end

  it "takes the expiry from Devise's configuration" do
    allow(User).to receive(:reset_password_within).and_return(1.hour)

    expect(reset_mail.text_part.decoded).to include("caduca en 1 hora y")
  end

  it "escapes the token in the URL" do
    expect(reset_mail("a+b/c&d=").text_part.decoded).to include("/reset-password?token=a%2Bb%2Fc%26d%3D")
  end

  context "with APP_WEB_URL" do
    let(:web_url) { "https://app.test.com/" }

    it "links to that origin, without a double slash" do
      expect(reset_mail.text_part.decoded).to include("https://app.test.com/reset-password?token=abc123")
    end
  end

  describe "#panel_reset_link" do
    let(:web_url) { "https://app.test.com" }
    let(:mail) { described_class.with(user: user, token: "a+b/c&d=").panel_reset_link }

    it "is the same email with a link to the backoffice, not to the app" do
      link = "http://example.com/admin/reset_password?token=a%2Bb%2Fc%26d%3D"

      expect(mail.to).to eq([ "ana@test.com" ])
      expect(mail.subject).to eq("Crea una contraseña nueva")
      expect(mail.html_part.decoded).to include("href=\"#{link}\"", "caduca en 6 horas")
      expect(mail.text_part.decoded).to include(link, "caduca en 6 horas")
      expect(mail.text_part.decoded).not_to include("app.test.com")
    end
  end

  describe "sender" do
    it "is the same for the user's and the admin's reset emails, not Devise's placeholder" do
      admin_mail = Devise::Mailer.reset_password_instructions(create(:admin), "abc123")

      expect(reset_mail.from).to eq(admin_mail.from)
      expect(admin_mail.from.sole).not_to include("example.com", "please-change-me")
      expect(Devise.mailer_sender).to eq(ENV.fetch("MAILER_FROM", "Nutriforma <no-reply@nutriforma.app>"))
    end

    it "uses MAILER_FROM when set" do
      allow(ENV).to receive(:fetch).with("MAILER_FROM", anything).and_return("Equipo <hola@test.com>")

      expect(reset_mail.from).to eq([ "hola@test.com" ])
    end
  end
end
