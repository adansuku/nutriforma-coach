FactoryBot.define do
  factory :session_exercise do
    session
    exercise
    sets { 3 }
    reps { "8-10" }
    rpe { 8 }
    rest_seconds { 90 }
    position { 1 }
  end
end
