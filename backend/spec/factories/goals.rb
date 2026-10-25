FactoryBot.define do
  factory :goal do
    profile
    event_type { "10k" }
    target_date { 3.months.from_now.to_date }
    target_metric { "sub-50min" }
    starting_level { "intermediate" }
    priority { 1 }
    status { "active" }
  end
end
