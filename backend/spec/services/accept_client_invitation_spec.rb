# frozen_string_literal: true

require "rails_helper"

RSpec.describe AcceptClientInvitation do
  include ActiveSupport::Testing::TimeHelpers

  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:user) { create(:user, email: "luis@test.com") }
  let(:link) { create(:coach_client, organization: organization, coach: coach, email: "luis@test.com") }

  def accept(target = link, as: user)
    described_class.new(user: as, coach_client: target).call
  end

  it "activates the link with the user as client" do
    freeze_time do
      accept

      expect(link.reload).to have_attributes(status: "active", client_id: user.id, accepted_at: Time.current)
    end
  end

  it "matches the email case-insensitively" do
    link.update_column(:email, "LUIS@test.com")

    expect(accept.client).to eq(user)
  end

  it "lets anyone with a code-only invitation accept it" do
    code_only = create(:coach_client, organization: organization, coach: coach)

    expect(accept(code_only, as: create(:user)).status).to eq("active")
  end

  {
    "an expired invitation" => [ ->(l) { l.update!(expires_at: 1.minute.ago) }, /caducado/ ],
    "an accepted invitation" => [ ->(l) { l.update!(status: "active", client: create(:user)) }, /ya no está disponible/ ],
    "a revoked invitation" => [ ->(l) { l.update!(status: "archived", archived_at: Time.current) }, /ya no está disponible/ ]
  }.each do |name, (setup, message)|
    it "rejects #{name}" do
      instance_exec(link, &setup)

      expect { accept }.to raise_error(ActiveRecord::RecordInvalid, message)
      expect(user.reload.coach_links).to be_empty
    end
  end

  it "rejects another email" do
    expect { accept(as: create(:user)) }.to raise_error(ActiveRecord::RecordInvalid, /otro email/)
    expect(link.reload).to be_invited
  end

  it "rejects a member of the organization (e.g. the coach themself)" do
    code_only = create(:coach_client, organization: organization, coach: coach)

    expect { accept(code_only, as: coach) }.to raise_error(ActiveRecord::RecordInvalid, /miembro de esta organización/)
  end

  it "rejects a user who already has an active coach" do
    create(:coach_client, :active, client: user)

    expect { accept }.to raise_error(ActiveRecord::RecordInvalid, /Ya tienes un entrenador/)
    expect(link.reload).to be_invited
  end

  it "rejects the invitation when its coach was removed from the organization" do
    link
    organization.memberships.find_by(user_id: coach.id).destroy!

    expect { accept }.to raise_error(ActiveRecord::RecordInvalid, /ya no es entrenador/)
    expect(link.reload).to be_invited
  end

  it "rejects the invitation when its coach was demoted to assistant" do
    link
    organization.memberships.find_by(user_id: coach.id).update!(role: "assistant")

    expect { accept }.to raise_error(ActiveRecord::RecordInvalid, /ya no es entrenador/)
  end

  it "accepts again after the previous link was archived" do
    create(:coach_client, :active, :archived, client: user)

    expect(accept.status).to eq("active")
  end

  it "turns a concurrent duplicate activation into a 422 error, not a 500" do
    allow(link).to receive(:update!).and_raise(ActiveRecord::RecordNotUnique)

    expect { accept }.to raise_error(ActiveRecord::RecordInvalid, /Ya tienes un entrenador/)
  end
end
