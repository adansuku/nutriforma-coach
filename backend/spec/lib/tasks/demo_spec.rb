# frozen_string_literal: true

require "rails_helper"

# NUTRI-065: the rake tasks around Demo::SeedCoachOrganization.
RSpec.describe "demo tasks" do
  before do
    Rails.application.load_tasks unless Rake::Task.task_defined?("demo:seed")
    Rake::Task["demo:seed"].reenable
    Rake::Task["demo:clear"].reenable
    Rake::Task["demo:ensure"].reenable
  end

  # Boot of a demo deploy (DEMO_SEED_ON_BOOT=1, docs/04-stack/despliegue-render.md).
  describe "demo:ensure" do
    it "seeds the demo when there is none and leaves a recent one alone" do
      seed_catalog!

      expect { Rake::Task["demo:ensure"].invoke }.to output(/demo:seed - #{Demo::Accounts.organization_name}/).to_stdout
      organization = Organization.find_by!(name: Demo::Accounts.organization_name)

      Rake::Task["demo:ensure"].reenable
      Rake::Task["demo:seed"].reenable
      expect { Rake::Task["demo:ensure"].invoke }.to output(/nothing to do/).to_stdout
      expect(Organization.find_by!(name: Demo::Accounts.organization_name).id).to eq(organization.id)
    end

    it "rebuilds a demo older than DEMO_MAX_AGE_DAYS" do
      seed_catalog!
      expect { Rake::Task["demo:seed"].invoke }.to output.to_stdout
      stale =Organization.find_by!(name: Demo::Accounts.organization_name)
      stale.update_columns(created_at: 8.days.ago)
      Rake::Task["demo:seed"].reenable

      expect { Rake::Task["demo:ensure"].invoke }.to output(/demo:seed - /).to_stdout
      expect(Organization.find_by!(name: Demo::Accounts.organization_name).id).not_to eq(stale.id)
    end

    it "refuses to run in production" do
      allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new("production"))

      expect { Rake::Task["demo:ensure"].invoke }.to raise_error(Demo::Error)
      expect(Organization.where(name: Demo::Accounts.organization_name)).to be_empty
    end
  end

  it "demo:seed builds the demo organization and demo:clear removes it" do
    seed_catalog!
    retired = Demo::Accounts.retired_client_emails.map { |email| create(:user, email: email) }

    expect { Rake::Task["demo:seed"].invoke }
      .to output(/Nutriforma Demo Coaching.*#{Demo::Accounts::PASSWORD}.*owner@demo\.nutriforma\.dev/m).to_stdout
    expect(Organization.where(name: Demo::Accounts.organization_name)).to be_present
    expect(User.where(id: retired.map(&:id)).count).to eq(2)

    expect { Rake::Task["demo:clear"].invoke }.to output(/demo:clear/).to_stdout
    expect(Organization.where(name: Demo::Accounts.organization_name)).to be_empty
    expect(User.where(email: Demo::Accounts.all_emails + Demo::Accounts.retired_client_emails)).to be_empty
  end

  it "refuses to run in production" do
    allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new("production"))

    expect { Rake::Task["demo:seed"].invoke }.to raise_error(Demo::Error)
    expect { Rake::Task["demo:clear"].invoke }.to raise_error(Demo::Error)
    expect(Organization.where(name: Demo::Accounts.organization_name)).to be_empty
  end
end
