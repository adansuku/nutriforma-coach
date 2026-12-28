# frozen_string_literal: true

require "rails_helper"

# Every cell of the (provisional) permission matrix of
# docs/11-plataforma-entrenador/vision.md §Actores y permisos, plus
# reassign_clients (NUTRI-044).
RSpec.describe Organizations::PermissionMatrix do
  expected = {
    manage_members:         { owner: :all, coach: false, assistant: false,      athlete: false },
    configure_organization: { owner: :all, coach: false, assistant: false,      athlete: false },
    view_clients:           { owner: :all, coach: :own,  assistant: :assigned,  athlete: false },
    invite_clients:         { owner: :all, coach: :all,  assistant: false,      athlete: false },
    edit_library:           { owner: :all, coach: :all,  assistant: :draft,     athlete: false },
    publish_library:        { owner: :all, coach: :own,  assistant: false,      athlete: false },
    assign_plans:           { owner: :all, coach: :own,  assistant: false,      athlete: false },
    generate_ai:            { owner: :all, coach: :all,  assistant: :draft,     athlete: false },
    view_client_data:       { owner: :all, coach: :own,  assistant: :read_only, athlete: :own },
    reassign_clients:       { owner: :all, coach: false, assistant: false,      athlete: false }
  }

  it "covers exactly the nine actions of the vision plus reassign_clients" do
    expect(described_class::ACTIONS).to match_array(expected.keys)
  end

  it "covers exactly the four roles" do
    expect(described_class::ROLES).to eq(%i[owner coach assistant athlete])
  end

  expected.each do |action, row|
    row.each do |role, reach|
      describe "#{role} on #{action}" do
        it "has reach #{reach.inspect}" do
          expect(described_class.scope_for(role, action)).to eq(reach)
        end

        it "is #{reach ? 'allowed' : 'denied'}" do
          expect(described_class.allowed?(role, action)).to eq(reach != false)
        end

        it "accepts string role and action" do
          expect(described_class.scope_for(role.to_s, action.to_s)).to eq(reach)
        end
      end
    end
  end

  describe "unknown inputs" do
    it "denies a nil role (not a member)" do
      expect(described_class.scope_for(nil, :manage_members)).to be(false)
      expect(described_class.allowed?(nil, :view_client_data)).to be(false)
    end

    it "denies an unknown role" do
      expect(described_class.scope_for(:superhero, :generate_ai)).to be(false)
    end

    it "raises on an unknown action" do
      expect { described_class.scope_for(:owner, :fly) }
        .to raise_error(described_class::UnknownAction, /fly/)
    end
  end
end
