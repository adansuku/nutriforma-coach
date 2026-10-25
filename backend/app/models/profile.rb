# frozen_string_literal: true

# Initial questionnaire data. Basis for all personalization.
# See docs/02-datos/esquema-bd.md → PROFILE.
class Profile < ApplicationRecord
  belongs_to :user
  has_many :injuries, dependent: :destroy
  has_many :goals, dependent: :destroy

  GOALS      = %w[lose_fat strength performance health rehab].freeze
  SPORTS     = %w[trail road strength].freeze
  LEVELS     = %w[beginner intermediate advanced].freeze
  EQUIPMENTS = %w[home gym].freeze

  validates :goal, inclusion: { in: GOALS }, allow_nil: true
  validates :sport, inclusion: { in: SPORTS }, allow_nil: true
  validates :level, inclusion: { in: LEVELS }, allow_nil: true
  validates :equipment, inclusion: { in: EQUIPMENTS }, allow_nil: true
  validates :user_id, uniqueness: true
end
