FactoryBot.define do
  factory :profile do
    user
    age { 34 }
    sex { "male" }
    weight { 78.4 }
    height { 178.0 }
    goal { "lose_fat" }
    sport { "trail" }
    level { "intermediate" }
    days_per_week { 4 }
    session_minutes { 45 }
    equipment { "gym" }
  end
end
