# frozen_string_literal: true

FactoryBot.define do
  factory :manual_entry do
    sequence(:title) { |n| "Entry #{n}" }
    category { "training" }
    position { 0 }
    body { "## What it does\n\nSome **Markdown**." }
  end
end
