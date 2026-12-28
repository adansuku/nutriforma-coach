# frozen_string_literal: true

require "rails_helper"

# ImageStylePolicy: the configure_organization cell of the permission matrix
# (NUTRI-057). Owner (and staff in support mode) only; global styles never.
RSpec.describe ImageStylePolicy do
  let(:organization) { create(:organization) }
  let(:style) { create(:image_style, organization: organization) }
  let(:other_style) { create(:image_style) }
  let(:global_style) { create(:image_style, :global, :active) }

  def member(role)
    create(:membership, organization: organization, role: role).user
  end

  def support
    SupportActor.new(admin: create(:admin), organization: organization)
  end

  def actor(role)
    case role
    when :outsider then create(:user, :coach)
    when :athlete then create(:user)
    when :support then support
    else member(role.to_s)
    end
  end

  {
    owner: true, coach: false, assistant: false, athlete: false, outsider: false, support: true
  }.each do |role, allowed|
    it "#{role}: index?/create?/show?/update?/destroy?/preview? → #{allowed}" do
      user = actor(role)

      expect(described_class.new(user, organization).index?).to be(allowed)
      expect(described_class.new(user, organization).create?).to be(allowed)
      %i[show? update? destroy? preview?].each do |action|
        expect(described_class.new(user, style).public_send(action)).to be(allowed)
      end
    end
  end

  it "never allows another organization's style or a global one, even to an owner or support" do
    [ member("owner"), support ].each do |user|
      %i[show? update? destroy? preview?].each do |action|
        expect(described_class.new(user, other_style).public_send(action)).to be(false)
        expect(described_class.new(user, global_style).public_send(action)).to be(false)
      end
    end
  end

  it "scopes to the styles of organizations where the actor may configure" do
    owner = member("owner")
    style
    other_style
    global_style

    expect(described_class::Scope.new(owner, ImageStyle).resolve).to eq([ style ])
    expect(described_class::Scope.new(support, ImageStyle).resolve).to eq([ style ])
    expect(described_class::Scope.new(member("coach"), ImageStyle).resolve).to be_empty
    expect(described_class::Scope.new(create(:user), ImageStyle).resolve).to be_empty
  end
end
