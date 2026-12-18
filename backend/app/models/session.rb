# frozen_string_literal: true

# A day within a training plan. See docs/02-datos/esquema-bd.md → SESSION.
# NUTRI-048: a coach can put several sessions on a day (`position` orders
# them) and copy them from a block, with its name, sport and notes;
# `calendar_operation` is the operation that wrote it (undo).
class Session < ApplicationRecord
  include PlanOrigin

  # `type` is a domain column (strength/run/mixed/rest), not Rails STI.
  self.inheritance_column = nil

  belongs_to :training_plan
  belongs_to :calendar_operation, optional: true
  has_many :session_exercises, -> { order(:position) }, dependent: :destroy, inverse_of: :session
  has_many :exercises, through: :session_exercises

  # Engine types (MVP 1).
  TYPES = %w[strength run run_quality mixed rest].freeze
  # Engine types plus every sport's session types (a coach's session).
  ALL_TYPES = (TYPES | Sport::SESSION_TYPES).freeze
  MAX_NAME_LENGTH = Block::MAX_NAME_LENGTH

  validates :allow_substitutions, inclusion: { in: [ true, false ] }
  validates :type, inclusion: { in: ALL_TYPES }, allow_nil: true
  validates :name, length: { maximum: MAX_NAME_LENGTH }
  validates :notes, length: { maximum: 2000 }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
