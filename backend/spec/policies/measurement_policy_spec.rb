# frozen_string_literal: true

require "rails_helper"

RSpec.describe MeasurementPolicy do
  let(:owner) { create(:user) }
  let(:other) { create(:user) }
  let(:measurement) { create(:measurement, user: owner) }

  describe "as the owner" do
    it { expect(described_class.new(owner, measurement).create?).to be true }
    it { expect(described_class.new(owner, owner).index?).to be true }
  end

  describe "as another user" do
    it { expect(described_class.new(other, measurement).create?).to be false }
    it { expect(described_class.new(other, owner).index?).to be false }
  end
end
