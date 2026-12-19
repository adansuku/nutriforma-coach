# frozen_string_literal: true

# Sports catalog (NUTRI-049). Source of truth for `Exercise#sport` and
# `Profile#sport`. Rows come from config/sports.yml via `SportCatalog.sync!`;
# display names and labels are i18n (`sports.*`), never stored.
# See docs/02-datos/esquema-bd.md → SPORT.
class Sport < ApplicationRecord
  # Closed vocabularies: every sport's session_types/metrics is a subset.
  SESSION_TYPES = %w[
    run run_quality long_run hill_repeats strength mobility technique bag_work
    sparring conditioning match simulation wod ride intervals long_ride swim recovery
  ].freeze
  METRICS = %w[
    sets reps weight_kg rir rpe rounds work_seconds rest_seconds duration_minutes
    distance_m elevation_gain_m pace heart_rate_zone power_watts
  ].freeze

  # Sports whose exercises and blocks also serve another one, so their rows
  # are not duplicated (NUTRI-115). One way: a gym athlete uses the strength
  # content, filtering by strength never brings gym rows.
  SHARED_CONTENT = { "gym" => %w[strength] }.freeze

  validates :key, presence: true, uniqueness: true, format: { with: /\A[a-z][a-z0-9_]*\z/ }
  validate :session_types_must_be_known
  validate :metrics_must_be_known

  scope :active, -> { where(active: true) }
  scope :ordered, -> { order(:position, :key) }

  def self.keys
    active.pluck(:key)
  end

  def self.engine_supported?(key)
    active.exists?(key: key, engine_supported: true)
  end

  def self.engine_supported_keys
    active.where(engine_supported: true).pluck(:key)
  end

  # The sports whose exercises and blocks fit this one, its own first: what
  # every filter by sport uses. An unknown key is only itself (no rows).
  def self.content_keys(key)
    [ key, *SHARED_CONTENT.fetch(key.to_s, []) ]
  end

  # Vocabularies allowed for a sport key (NUTRI-046). No sport, or an
  # unknown one (reported on the referencing record's `sport`), falls back
  # to the whole closed vocabulary.
  def self.metrics_for(key)
    (key.present? && find_by(key: key)&.metrics) || METRICS
  end

  def self.session_types_for(key)
    (key.present? && find_by(key: key)&.session_types) || SESSION_TYPES
  end

  def self.name_for(key)
    I18n.t("sports.names.#{key}", default: key.to_s.humanize)
  end

  def name
    self.class.name_for(key)
  end

  private

  def session_types_must_be_known
    unknown = Array(session_types) - SESSION_TYPES
    errors.add(:session_types, :unknown_values, value: unknown.join(", ")) if unknown.any?
  end

  def metrics_must_be_known
    unknown = Array(metrics) - METRICS
    errors.add(:metrics, :unknown_values, value: unknown.join(", ")) if unknown.any?
  end
end
