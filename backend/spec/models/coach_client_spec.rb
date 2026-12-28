# frozen_string_literal: true

require "rails_helper"

RSpec.describe CoachClient, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  it "has a valid factory" do
    expect(build(:coach_client)).to be_valid
    expect(build(:coach_client, :active)).to be_valid
  end

  it { is_expected.to belong_to(:organization) }
  it { is_expected.to belong_to(:coach).class_name("User") }
  it { is_expected.to belong_to(:client).class_name("User").optional }

  describe "invited_by on a persisted link" do
    subject { create(:coach_client) }

    it { is_expected.to belong_to(:invited_by).class_name("User").optional }
  end

  it { is_expected.to have_many(:coach_client_assistants).dependent(:destroy) }
  it { is_expected.to have_many(:assistants).through(:coach_client_assistants) }
  it { is_expected.to validate_inclusion_of(:status).in_array(described_class::STATUSES) }

  it "defaults to an invited link without client and without engine plans" do
    link = create(:coach_client)

    expect(link).to have_attributes(status: "invited", client_id: nil, engine_plans: false)
    expect(link).to be_invited
  end

  it "requires the inviter on create" do
    expect(build(:coach_client, invited_by: nil)).not_to be_valid
  end

  it "keeps the link when the inviter is gone (invited_by is nullable)" do
    link = create(:coach_client)

    expect(link.update(invited_by: nil)).to be(true)
  end

  it "requires a client when active" do
    expect(build(:coach_client, status: "active", client: nil)).not_to be_valid
  end

  describe "email" do
    it "is optional (code-only invitation)" do
      expect(create(:coach_client, email: nil).email).to be_nil
    end

    it "is normalized (strip + downcase) and a blank one becomes nil" do
      expect(create(:coach_client, email: "  Luis@Test.COM ").email).to eq("luis@test.com")
      expect(create(:coach_client, email: "   ").email).to be_nil
    end

    it "rejects a malformed email" do
      expect(build(:coach_client, email: "not-an-email")).not_to be_valid
    end
  end

  describe "code" do
    it "generates an 8-character code from the unambiguous alphabet" do
      code = create(:coach_client).code

      expect(code).to match(/\A[ABCDEFGHJKLMNPQRSTUVWXYZ23456789]{8}\z/)
    end

    it "generates different codes" do
      expect(create(:coach_client).code).not_to eq(create(:coach_client).code)
    end

    it "retries when the generated code already exists" do
      taken = create(:coach_client).code
      allow(described_class).to receive(:generate_code).and_return(taken, "ZZZZ2222")

      expect(create(:coach_client).code).to eq("ZZZZ2222")
    end

    it "is unique in the database" do
      taken = create(:coach_client).code
      link = build(:coach_client, code: taken)

      expect { link.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "builds the deep link" do
      link = create(:coach_client)

      expect(link.invite_url).to eq("nutriforma://join/#{link.code}")
    end
  end

  describe "expiry" do
    it "expires in 7 days by default" do
      freeze_time do
        expect(create(:coach_client).expires_at).to eq(7.days.from_now)
      end
    end

    it "is expired only while invited and past expires_at" do
      expect(build(:coach_client, :expired)).to be_expired
      expect(build(:coach_client)).not_to be_expired
      expect(build(:coach_client, :active, expires_at: 1.day.ago)).not_to be_expired
    end

    it "shows `expired` as the display status of an expired invitation" do
      expect(build(:coach_client, :expired).display_status).to eq("expired")
      expect(build(:coach_client, :active).display_status).to eq("active")
    end
  end

  describe ".statuses_from_param" do
    it "parses a comma-separated list, ignoring unknown values" do
      expect(described_class.statuses_from_param("active, archived,bogus")).to eq(%w[active archived])
    end

    it "defaults to invited + active" do
      expect(described_class.statuses_from_param(nil)).to eq(%w[invited active])
      expect(described_class.statuses_from_param("bogus")).to eq(%w[invited active])
    end
  end

  describe "scopes" do
    it "pending = invited and not expired" do
      open = create(:coach_client)
      create(:coach_client, :expired)
      create(:coach_client, :active)
      create(:coach_client, :archived)

      expect(described_class.pending).to eq([ open ])
    end
  end

  it "allows only one active link per client" do
    client = create(:user)
    create(:coach_client, :active, client: client)

    expect { create(:coach_client, :active, client: client) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "allows archived links next to the active one" do
    client = create(:user)
    create(:coach_client, :active, client: client)

    expect { create(:coach_client, :archived, client: client) }.not_to raise_error
  end

  it "raises RecordInvalid with an i18n'd base error on reject!" do
    link = build(:coach_client)

    expect { link.reject!(:expired) }
      .to raise_error(ActiveRecord::RecordInvalid, /La invitación ha caducado/)
  end
end

RSpec.describe CoachClientAssistant, type: :model do
  subject { create(:coach_client_assistant) }

  it { is_expected.to belong_to(:coach_client) }
  it { is_expected.to belong_to(:assistant).class_name("User") }
  it { is_expected.to validate_uniqueness_of(:assistant_id).scoped_to(:coach_client_id).case_insensitive }
end
