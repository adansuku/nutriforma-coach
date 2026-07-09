# frozen_string_literal: true

# A day within a training plan. See docs/02-datos/esquema-bd.md → SESSION.
class Session < ApplicationRecord
  # `type` is a domain column (strength/run/mixed/rest), not Rails STI.
  self.inheritance_column = nil

  belongs_to :training_plan
  has_many :session_exercises, -> { order(:position) }, dependent: :destroy, inverse_of: :session
  has_many :exercises, through: :session_exercises

  TYPES = %w[strength run run_quality mixed rest].freeze

  validates :type, inclusion: { in: TYPES }, allow_nil: true
end
