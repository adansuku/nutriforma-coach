FactoryBot.define do
  factory :measurement do
    user
    date { Date.new(2026, 1, 12) }
    weight { 78.4 }
  end
end
