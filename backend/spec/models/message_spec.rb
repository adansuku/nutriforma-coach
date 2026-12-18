# frozen_string_literal: true

require "rails_helper"

RSpec.describe Message do
  subject(:message) { build(:message) }

  it { is_expected.to be_valid }

  it "needs a body of at most 2000 characters" do
    message.body = " "
    expect(message).not_to be_valid
    message.body = "a" * 2001
    expect(message).not_to be_valid
    message.body = "a" * 2000
    expect(message).to be_valid
  end

  it "accepts an https image URL only" do
    message.image_url = "https://cdn.example.com/a.png"
    expect(message).to be_valid
    [ "http://cdn.example.com/a.png", "javascript:alert(1)", "not a url", "https://" ].each do |url|
      message.image_url = url
      expect(message).not_to be_valid, url
    end
  end

  it "rejects both anchors at once" do
    message.session = create(:session)
    message.meal = create(:meal)

    expect(message).not_to be_valid
    expect(message.errors.full_messages.to_sentence).to eq(I18n.t("activerecord.errors.models.message.attributes.base.single_anchor"))
  end

  it "keeps the message when its anchor is deleted" do
    session = create(:session)
    saved = create(:message, session: session)

    session.destroy!

    expect(saved.reload.session_id).to be_nil
  end
end
