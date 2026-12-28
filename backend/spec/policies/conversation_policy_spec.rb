# frozen_string_literal: true

require "rails_helper"

RSpec.describe ConversationPolicy do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization).user }
  let(:other_coach) { create(:membership, organization: organization).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:outsider) { create(:membership, :owner).user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let!(:conversation) { Conversation.for_link(link) }

  before { create(:coach_client_assistant, coach_client: link, assistant: assistant) }

  def resolve(user)
    described_class::Scope.new(user, Conversation).resolve.to_a
  end

  it "follows the permission matrix" do
    expectations = { owner => [ true, true ], coach => [ true, true ], link.client => [ true, true ],
                     assistant => [ true, false ], other_coach => [ false, false ], outsider => [ false, false ] }

    expectations.each do |user, (show, write)|
      policy = described_class.new(user, conversation)
      expect([ policy.show?, policy.write?, policy.read? ]).to eq([ show, write, write ]), user.email
    end
  end

  it "shows the conversations in reach only" do
    expect(resolve(owner)).to eq([ conversation ])
    expect(resolve(coach)).to eq([ conversation ])
    expect(resolve(assistant)).to eq([ conversation ])
    expect(resolve(other_coach)).to be_empty
    expect(resolve(outsider)).to be_empty
    expect(resolve(link.client)).to be_empty
  end

  it "keeps an archived link readable but closed to writes" do
    link.update!(status: "archived")

    expect(resolve(owner)).to eq([ conversation ])
    [ owner, coach, link.client ].each do |user|
      policy = described_class.new(user, conversation.reload)
      expect([ policy.show?, policy.write?, policy.read? ]).to eq([ true, false, false ])
    end
  end

  it "answers index? for members who view client data" do
    expect(described_class.new(assistant, organization).index?).to be(true)
    expect(described_class.new(outsider, organization).index?).to be(false)
  end
end
