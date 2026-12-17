# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin do
  describe "support events (NUTRI-075)" do
    it "can't be destroyed while it has support events, keeping the audit trail" do
      admin = create(:support_event).admin

      expect(admin.destroy).to be(false)
      expect(admin.errors[:base]).to be_present
      expect(described_class.exists?(admin.id)).to be(true)
    end

    it "is destroyed when it has no support events" do
      admin = create(:admin)

      expect { admin.destroy }.to change(described_class, :count).by(-1)
    end
  end
end
