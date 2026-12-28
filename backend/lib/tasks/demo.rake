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

  desc "Seed the demo unless a recent one exists (boot of a demo deploy with DEMO_SEED_ON_BOOT=1; never runs in production)"
  task ensure: :environment do
    Demo::Guard.call!

    # The demo is dated from the day it is seeded (this week's check-ins, the
    # plan weeks), so one older than DEMO_MAX_AGE_DAYS is rebuilt.
    max_age = Integer(ENV.fetch("DEMO_MAX_AGE_DAYS", 7)).days
    organization = Organization.find_by(name: Demo::Accounts.organization_name)
    recent = organization && organization.created_at > max_age.ago && User.exists?(email: Demo::Accounts.athlete_email)

    if recent
      puts "demo:ensure - demo seeded on #{organization.created_at.to_date}, nothing to do"
    else
      Rake::Task["demo:seed"].invoke
    end
  end

  desc "Remove only the demo organization, its users (also of earlier demos) and the demo athlete (never runs in production)"
  task clear: :environment do
    Demo::Guard.call!

    Demo::ClearCoachOrganization.new(retired: true).call
    Demo::SeedAthlete.clear
    puts "demo:clear - demo organization and users removed"
  end
end
