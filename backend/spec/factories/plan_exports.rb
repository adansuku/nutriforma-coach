# frozen_string_literal: true

FactoryBot.define do
  factory :plan_export do
    coach_client factory: %i[coach_client active]
    starts_on { Date.new(2026, 12, 14) }
    ends_on { Date.new(2027, 1, 10) }

    # Rendered, with a (dummy) file.
    trait :ready do
      status { "succeeded" }
      finished_at { 1.minute.ago }
      file { { io: StringIO.new("%PDF-1.3 fake"), filename: "plan.pdf", content_type: "application/pdf" } }
    end

    trait :failed do
      status { "failed" }
      error_code { "render_failed" }
      finished_at { 1.minute.ago }
    end
  end
end
