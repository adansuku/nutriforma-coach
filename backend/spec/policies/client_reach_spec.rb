# frozen_string_literal: true

require "rails_helper"

# ClientReach maps a matrix cell to the coach links the user reaches
# (NUTRI-044/048/050). :read_only (assistant on view_client_data) reaches
# the assigned clients, like :assigned.
RSpec.describe ClientReach do
  let(:policy_class) do
    Class.new(OrganizationScopedPolicy) do
      include ClientReach
      public :in_reach?
    end
  end
  let(:organization) { create(:organization) }
  let(:user) { create(:membership, :assistant, organization: organization).user }
  let(:link) { create(:coach_client, :active, organization: organization) }

  def reach(cell)
    allow(Organizations::PermissionMatrix).to receive(:scope_for).with("assistant", :view_client_data).and_return(cell)
    policy_class.new(user, link).in_reach?(:view_client_data)
  end

  it "reaches every client for :all and none for false or a cell it doesn't know" do
    expect([ reach(:all), reach(false), reach(:draft) ]).to eq([ true, false, false ])
  end

  it "reaches the coach's own clients for :own" do
    expect(reach(:own)).to be(false)

    link.update!(coach: user)
    expect(reach(:own)).to be(true)
  end

  %i[assigned read_only].each do |cell|
    it "reaches only the assigned clients for :#{cell}" do
      expect(reach(cell)).to be(false)

      create(:coach_client_assistant, coach_client: link, assistant: user)
      expect(reach(cell)).to be(true)
    end
  end
end
