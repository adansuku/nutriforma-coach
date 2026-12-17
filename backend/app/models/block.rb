# frozen_string_literal: true

# A reusable block of an organization (NUTRI-046): a training session (its
# exercises in BlockExercise), or a week/program composed of other blocks
# (BlockSlot). The nutrition kinds are reserved for NUTRI-047. Writes go
# through Blocks::SaveBlock; authorization reuses LibraryItemPolicy, which is
# why a block answers `global?` (never) and `published?`.
# See docs/02-datos/esquema-bd.md → BLOCK.
class Block < ApplicationRecord
  include SportReference

  KINDS = %w[training_session training_week training_program meal nutrition_day nutrition_week].freeze
  TRAINING_KINDS = %w[training_session training_week training_program].freeze
  COMPOSITE_KINDS = %w[training_week training_program].freeze
  STATUSES = %w[draft published].freeze
  SOURCES = %w[manual plan ai].freeze
  MAX_TAGS = 20
  MAX_TAG_LENGTH = 40

  belongs_to :organization
  belongs_to :created_by, class_name: "User", optional: true

  # A block used inside another one can't be deleted: destroy returns false
  # (destroy! raises RecordNotDestroyed) before touching anything. The
  # block_slots.child_block_id FK restricts it as well.
  has_many :parent_slots, class_name: "BlockSlot", foreign_key: :child_block_id,
                          inverse_of: :child_block, dependent: :restrict_with_error
  has_many :block_exercises, -> { order(:position, :id) }, dependent: :destroy, inverse_of: :block
  has_many :exercises, through: :block_exercises
  has_many :slots, -> { order(:day_offset, :position, :id) }, class_name: "BlockSlot",
                   foreign_key: :parent_block_id, inverse_of: :parent_block, dependent: :destroy

  normalizes :tags, with: ->(tags) { Array(tags).map { |tag| tag.to_s.strip }.compact_blank.uniq }, apply_to_nil: true

  validates :name, presence: true, length: { maximum: 120 }
  validates :description, length: { maximum: 2000 }
  validates :kind, inclusion: { in: KINDS }
  validates :status, inclusion: { in: STATUSES }
  validates :source, inclusion: { in: SOURCES }
  validates :version, numericality: { only_integer: true, greater_than: 0 }
  validate :kind_unchanged, on: :update
  validate :tags_within_limits, if: :will_save_change_to_tags?
  validate :session_type_must_fit_sport,
           if: -> { session_type.present? && (will_save_change_to_session_type? || will_save_change_to_sport?) }

  # i18n display name of a kind ("semana de entrenamiento").
  def self.kind_name(kind)
    I18n.t("blocks.kinds.#{kind}", default: kind.to_s)
  end

  # Never global for now (organization_id is NOT NULL): see LibraryItemPolicy.
  def global?
    false
  end

  def published?
    status == "published"
  end

  def session?
    kind == "training_session"
  end

  def composite?
    COMPOSITE_KINDS.include?(kind)
  end

  private

  def kind_unchanged
    errors.add(:kind, :immutable) if will_save_change_to_kind?
  end

  def tags_within_limits
    errors.add(:tags, :too_many, count: MAX_TAGS) if tags.size > MAX_TAGS
    errors.add(:tags, :too_long, count: MAX_TAG_LENGTH) if tags.any? { |tag| tag.length > MAX_TAG_LENGTH }
  end

  def session_type_must_fit_sport
    errors.add(:session_type, :inclusion, value: session_type) unless Sport.session_types_for(sport).include?(session_type)
  end
end
