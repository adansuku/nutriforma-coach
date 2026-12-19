# frozen_string_literal: true

require "rails_helper"

RSpec.describe ManualEntryPolicy do
  let!(:entry) { create(:manual_entry) }

  def policy(user)
    described_class.new(user, entry)
  end

  def scoped(user)
    described_class::Scope.new(user, ManualEntry).resolve
  end

  it "lets an operator read and write but not delete" do
    operator = build(:admin, role: "operator")

    expect([ :index?, :show?, :new?, :create?, :edit?, :update? ].map { |q| policy(operator).public_send(q) }).to all(be(true))
    expect(policy(operator).destroy?).to be(false)
    expect(scoped(operator)).to contain_exactly(entry)
  end

  it "lets a superadmin delete" do
    expect(policy(build(:admin, role: "superadmin")).destroy?).to be(true)
  end

  it "denies everything to anyone who is not staff" do
    [ nil, build(:user) ].each do |user|
      expect([ :index?, :show?, :new?, :create?, :edit?, :update?, :destroy? ].map { |q| policy(user).public_send(q) }).to all(be(false))
      expect(scoped(user)).to be_empty
    end
  end
end
