# frozen_string_literal: true

# Internal team manual (NUTRI-040): see SeedManualEntries.
namespace :manual do
  desc "Create the missing internal manual entries from db/manual (never overwrites)"
  task seed: :environment do
    puts "manual:seed - #{SeedManualEntries.call.size} entries created"
  end
end
