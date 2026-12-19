# frozen_string_literal: true

# Demo data for showing the product (NUTRI-065). Development, staging and test
# only: see Demo::SeedCoachOrganization.
namespace :demo do
  desc "Build the demo coach organization and the standalone demo athlete (idempotent; never runs in production)"
  task seed: :environment do
    result = Demo::SeedCoachOrganization.call
    Demo::SeedAthlete.call
    puts "demo:seed - #{result.organization.name} (#{result.clients.size} clients)"
    puts "Password for every demo account: #{Demo::Accounts::PASSWORD}"
    Demo::Accounts.seeded_emails.each { |email| puts "  #{email}" }
    puts "Standalone athlete (no coach): #{Demo::Accounts.athlete_email}"
  end

  desc "Remove only the demo organization, its users (also of earlier demos) and the demo athlete (never runs in production)"
  task clear: :environment do
    Demo::Guard.call!

    Demo::ClearCoachOrganization.new(retired: true).call
    Demo::SeedAthlete.clear
    puts "demo:clear - demo organization and users removed"
  end
end
