FactoryBot.define do
  factory :checkin do
    user
    sequence(:week) { |n| n }
    date { Date.new(2026, 1, 12) }
    weight { 78.4 }
    energy { 3 }
    hunger { 3 }
    sleep { 3 }
    adherence { 4 }
    workouts_done { 3 }
  end
end
