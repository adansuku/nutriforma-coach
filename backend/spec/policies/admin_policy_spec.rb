# frozen_string_literal: true

require "rails_helper"

RSpec.describe AdminPolicy do
  let(:superadmin) { create(:admin, role: "superadmin") }
  let(:operator) { create(:admin, role: "operator") }
  let(:target_user) { create(:user) }

  describe "as superadmin" do
    it { expect(described_class.new(superadmin, target_user).subscription?).to be true }
  end

  describe "as operator" do
    it { expect(described_class.new(operator, target_user).subscription?).to be false }
  end
end
