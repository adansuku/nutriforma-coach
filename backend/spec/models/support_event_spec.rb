# frozen_string_literal: true

require "rails_helper"

RSpec.describe SupportEvent, type: :model do
  let(:admin) { create(:admin) }
  let(:organization) { create(:organization) }

  it { is_expected.to belong_to(:admin) }
  it { is_expected.to belong_to(:organization) }
  it { is_expected.to validate_inclusion_of(:action).in_array(described_class::ACTIONS) }

  it "records the five support actions" do
    expect(described_class::ACTIONS).to eq(%w[enter exit create update destroy])
  end

  it "stores the resource and the panel action" do
    block = create(:block, organization: organization)
    event = described_class.create!(admin: admin, organization: organization, action: "create",
                                    resource_type: "Block", resource_id: block.id, detail: "blocks#create")

    expect(event.reload).to have_attributes(resource_type: "Block", resource_id: block.id, detail: "blocks#create")
  end

  it "refuses an unknown action in the database too" do
    expect do
      described_class.insert!({ admin_id: admin.id, organization_id: organization.id, action: "peek", created_at: Time.current })
    end.to raise_error(ActiveRecord::StatementInvalid, /support_events_action_check/)
  end

  it "lists the newest first" do
    older = described_class.create!(admin: admin, organization: organization, action: "enter", created_at: 1.hour.ago)
    newer = described_class.create!(admin: admin, organization: organization, action: "exit")

    expect(described_class.recent).to eq([ newer, older ])
  end

  it "goes away with its organization" do
    described_class.create!(admin: admin, organization: organization, action: "enter")

    expect { organization.destroy! }.to change(described_class, :count).by(-1)
  end
end
