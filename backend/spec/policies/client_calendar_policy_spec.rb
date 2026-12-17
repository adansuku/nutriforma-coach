# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: reading a client's calendar is view_clients, writing it is
# assign_plans, both applied to the client's reach.
RSpec.describe ClientCalendarPolicy do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }

  def policy(user)
    described_class.new(user, link)
  end

  it "lets the owner and the client's coach read and write" do
    owner = create(:membership, :owner, organization: organization).user

    expect([ policy(owner).show?, policy(owner).edit? ]).to eq([ true, true ])
    expect([ policy(coach).show?, policy(coach).edit? ]).to eq([ true, true ])
  end

  it "lets an assigned assistant only read" do
    assistant = create(:membership, :assistant, organization: organization).user
    create(:coach_client_assistant, coach_client: link, assistant: assistant)

    expect([ policy(assistant).show?, policy(assistant).edit? ]).to eq([ true, false ])
  end

  it "denies another coach, an unassigned assistant, a non-member and the athlete" do
    users = [ create(:membership, organization: organization, role: "coach").user,
              create(:membership, :assistant, organization: organization).user, create(:user), link.client ]

    expect(users.map { |user| [ policy(user).show?, policy(user).edit? ] }).to all(eq([ false, false ]))
  end
end
