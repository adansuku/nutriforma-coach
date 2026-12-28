# frozen_string_literal: true

require "rails_helper"

RSpec.describe Messages::MarkRead do
  let(:link) { create(:coach_client, :active) }
  let(:conversation) { Conversation.for_link(link) }

  before do
    say(conversation, link.coach, "to client")
    say(conversation, link.client, "to coach")
  end

  it "stamps the client side and reads its notices only" do
    described_class.new(conversation: conversation, user: link.client).call

    expect(conversation.reload.client_read_at).to be_present
    expect(conversation.coach_read_at).to be_nil
    expect(conversation.unread_count(:client)).to eq(0)
    expect(conversation.unread_count(:coach)).to eq(1)
    expect(link.client.notices.unread.where(kind: "message_new")).to be_empty
    expect(link.coach.notices.unread.where(kind: "message_new").count).to eq(1)
  end

  it "stamps the coach side whoever of the coach side reads" do
    owner = create(:membership, :owner, organization: link.organization).user

    described_class.new(conversation: conversation, user: owner).call

    expect(conversation.reload.coach_read_at).to be_present
    expect(conversation.unread_count(:coach)).to eq(0)
    expect(link.coach.notices.unread.where(kind: "message_new")).to be_empty
  end
end
