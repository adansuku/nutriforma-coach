# frozen_string_literal: true

require "rails_helper"

RSpec.describe MemberPasswordForm do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user, password: "oldpass123") }
  let(:token) { user.send(:set_reset_password_token) }

  def form(password, confirmation = password)
    described_class.new(token: token, password: password, password_confirmation: confirmation)
  end

  it "sets the password" do
    expect(form("newpass123").save).to be(true)
    expect(user.reload.valid_password?("newpass123")).to be(true)
  end

  it "knows a usable token without using it" do
    expect(form(nil)).to be_usable_token
    expect(form(nil)).to be_usable_token

    travel(User.reset_password_within + 1.minute) { expect(form(nil)).not_to be_usable_token }
  end

  it "refuses a missing or unknown token, also with accounts that never asked for one" do
    create(:user)

    [ nil, "", " ", "wrong", "a\u0000b" ].each do |value|
      expect(described_class.new(token: value)).not_to be_usable_token
    end
  end

  it "checks the confirmation before touching the token" do
    allow(ResetPassword).to receive(:new)

    [ "other123", "", nil ].each do |confirmation|
      refused = form("newpass123", confirmation)

      expect(refused.save).to be(false)
      expect(refused.errors.to_hash).to eq(password_confirmation: [ "no coincide" ])
    end
    expect(ResetPassword).not_to have_received(:new)
  end

  {
    "abc" => "La contraseña es demasiado corta (6 caracteres mínimo)",
    "a" * 129 => "La contraseña es demasiado larga (128 caracteres máximo)",
    "" => "La contraseña no puede estar en blanco",
    "new\u0000pass123" => "La contraseña no es válida"
  }.each do |password, message|
    it "explains «#{message}» and keeps the token usable" do
      refused = form(password)

      expect(refused.save).to be(false)
      expect(refused.errors.full_messages).to eq([ message ])
      expect(refused.errors.attribute_names).to eq(%i[password])
      expect(form("newpass123").save).to be(true)
    end
  end

  it "reports a token used since the page was checked" do
    late = form("another123")
    form("newpass123").save

    expect(late.save).to be(false)
    expect(late.errors.full_messages).to eq([ I18n.t("activerecord.errors.models.user.attributes.base.invalid_reset_token") ])
  end
end
