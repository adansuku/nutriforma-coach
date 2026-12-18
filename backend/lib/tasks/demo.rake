# frozen_string_literal: true

# Demo data for showing the product (NUTRI-065). Development, staging and test
# only: see Demo::SeedCoachOrganization.
namespace :demo do
  desc "Build the demo coach organization (idempotent; never runs in production)"
  task seed: :environment do
    result = Demo::SeedCoachOrganization.call
    puts "demo:seed - #{result.organization.name} (#{result.clients.size} clients)"
    puts "Password for every demo account: #{Demo::Accounts::PASSWORD}"
    (Demo::Accounts::TEAM.keys.map { |role| Demo::Accounts.team_email(role) } +
     Demo::Accounts.all_emails.last(Demo::Accounts::CLIENTS.size)).each { |email| puts "  #{email}" }
  end

  desc "Remove only the demo organization and demo users (never runs in production)"
  task clear: :environment do
    Demo::Guard.call!

    Demo::ClearCoachOrganization.new.call
    puts "demo:clear - demo organization and users removed"
  end
end
