# frozen_string_literal: true

require "rails_helper"

# NUTRI-065: the rake tasks around Demo::SeedCoachOrganization.
RSpec.describe "demo tasks" do
  before do
    Rails.application.load_tasks unless Rake::Task.task_defined?("demo:seed")
    Rake::Task["demo:seed"].reenable
    Rake::Task["demo:clear"].reenable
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
