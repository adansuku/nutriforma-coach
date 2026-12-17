# frozen_string_literal: true

FactoryBot.define do
  factory :support_event do
    admin
    organization
    action { "enter" }
  end
end
