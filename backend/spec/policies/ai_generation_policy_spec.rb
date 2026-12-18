# frozen_string_literal: true

require "rails_helper"

# AiGenerationPolicy: the generate_ai cell of the permission matrix (NUTRI-055).
RSpec.describe AiGenerationPolicy do
  let(:organization) { create(:organization) }
  let(:generation) { create(:ai_generation, organization: organization) }
  let(:other_generation) { create(:ai_generation) }
  let(:global_generation) { create(:ai_generation, :global) }

  def member(role)
    create(:membership, organization: organization, role: role).user
  end

  # Athletes are never members of an organization: they have no role in it.
  def athlete
    create(:user)
  end

  def support
    SupportActor.new(admin: create(:admin), organization: organization)
  end

  def actor(role)
    case role
    when :outsider then create(:user, :coach)
    when :athlete then athlete
    when :support then support
    else member(role.to_s)
    end
  end

  {
    owner: true, coach: true, assistant: true, athlete: false, outsider: false, support: true
  }.each do |role, allowed|
    it "#{role}: index?/create?/show? → #{allowed}" do
      user = actor(role)

      expect(described_class.new(user, organization).index?).to be(allowed)
      expect(described_class.new(user, organization).create?).to be(allowed)
      expect(described_class.new(user, generation).show?).to be(allowed)
    end
  end

  it "never shows another organization's or a global generation" do
    owner = member("owner")

    expect(described_class.new(owner, other_generation).show?).to be(false)
    expect(described_class.new(owner, global_generation).show?).to be(false)
  end

  it "scopes to the generations of organizations where the user may generate" do
    owner = member("owner")
    generation
    other_generation
    global_generation

    expect(described_class::Scope.new(owner, AiGeneration).resolve).to eq([ generation ])
    expect(described_class::Scope.new(athlete, AiGeneration).resolve).to be_empty
    expect(described_class::Scope.new(support, AiGeneration).resolve).to eq([ generation ])
  end
end
