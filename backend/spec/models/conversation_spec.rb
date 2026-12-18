# frozen_string_literal: true

require "rails_helper"

RSpec.describe Conversation do
  let(:link) { create(:coach_client, :active) }
  let(:conversation) { described_class.for_link(link) }
  let(:coach) { link.coach }
  let(:client) { link.client }

  describe ".for_link" do
    it "creates it once for an active link" do
      expect { 2.times { described_class.for_link(link) } }.to change(described_class, :count).by(1)
    end

    it "builds an empty unsaved one for an archived link without history" do
      link.update!(status: "archived")

      expect(described_class.for_link(link)).to be_new_record
      expect(described_class.count).to eq(0)
    end

    it "keeps the history of an archived link" do
      existing = conversation
      link.update!(status: "archived")

      expect(described_class.for_link(link)).to eq(existing)
    end
  end

  describe "#side_of" do
    it "is client for the link's client and coach for anyone else" do
      expect(conversation.side_of(client)).to eq(:client)
      expect(conversation.side_of(coach)).to eq(:coach)
      expect(conversation.side_of(create(:user))).to eq(:coach)
    end
  end

  describe "unread counts" do
    it "counts what the other side wrote after the read stamp" do
      say(conversation, coach, "one")
      say(conversation, client, "two")

      expect(conversation.unread_count(:client)).to eq(1)
      expect(conversation.unread_count(:coach)).to eq(1)

      conversation.update!(client_read_at: Time.current + 1.second)
      expect(conversation.unread_count(:client)).to eq(0)
      expect(conversation.unread_count(:coach)).to eq(1)
    end

    it "is zero for an unsaved conversation" do
      link.update!(status: "archived")

      expect(described_class.for_link(link).unread_count(:coach)).to eq(0)
    end
  end

  it "is removed with its link, messages included" do
    say(conversation, coach)

    expect { link.destroy! }.to change(Message, :count).by(-1).and change(described_class, :count).by(-1)
  end
end
