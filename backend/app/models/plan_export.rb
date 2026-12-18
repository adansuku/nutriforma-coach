# frozen_string_literal: true

# A PDF of a client's plan asked for from the coach panel (NUTRI-039):
# PlanExports::Create makes it, PlanExports::Render fills `file`, at once for
# a short range or from PlanExportJob. `content` is what it includes
# (PlanPdf::Request::INCLUDES). Whoever reads the client's calendar may open
# it (ClientCalendarPolicy#show? on the link), while the link is active and
# until `expires_at`; then PlanExportSweepJob deletes it with its file.
# `requested_by` is null when staff asked for it in support mode.
# See docs/02-datos/esquema-bd.md → PLAN_EXPORT.
class PlanExport < ApplicationRecord
  STATUSES = %w[queued running succeeded failed].freeze
  FINISHED_STATUSES = %w[succeeded failed].freeze
  ERROR_CODES = %w[render_failed timed_out nothing_planned client_not_active].freeze
  MAX_DAYS = 92
  # Rendered within the request up to this many days; a longer one is queued.
  INLINE_DAYS = 7
  TTL = 7.days
  # Unfinished this long after being asked for means its worker died: well
  # over the retries of PlanExportJob (about 7 minutes, see BoundedRetries).
  STALE_AFTER = 1.hour

  belongs_to :coach_client
  belongs_to :requested_by, class_name: "User", optional: true
  has_one_attached :file

  attribute :expires_at, :datetime, default: -> { TTL.from_now }

  validates :status, inclusion: { in: STATUSES }
  validates :content, inclusion: { in: PlanPdf::Request::INCLUDES }
  validates :error_code, inclusion: { in: ERROR_CODES }, allow_nil: true
  validates :starts_on, :ends_on, :expires_at, presence: true
  validates :ends_on, comparison: { greater_than_or_equal_to: :starts_on }, if: -> { starts_on && ends_on }

  scope :unfinished, -> { where.not(status: FINISHED_STATUSES) }
  scope :stale, ->(now = Time.current) { unfinished.where(created_at: ...(now - STALE_AFTER)) }
  # Still on its way: waiting for a worker, or running.
  scope :pending, ->(now = Time.current) { unfinished.where(created_at: (now - STALE_AFTER)..) }
  scope :expired, ->(now = Time.current) { where(expires_at: ..now) }

  STATUSES.each do |value|
    define_method(:"#{value}?") { status == value }
  end

  def finished?
    FINISHED_STATUSES.include?(status)
  end

  def expired?
    expires_at <= Time.current
  end

  def pending?
    display_status.in?(%w[queued running])
  end

  def downloadable?
    succeeded? && !expired? && file.attached?
  end

  # What the panel shows: `expired` is derived, and one nobody will finish
  # reads as failed before the sweep marks it, so its card stops polling.
  def display_status
    return "expired" if expired?

    !finished? && created_at < STALE_AFTER.ago ? "failed" : status
  end

  # Why it failed, nil otherwise.
  def error_message
    I18n.t("plan_pdf.export_errors.#{error_code || 'timed_out'}") if display_status == "failed"
  end

  def pdf_request
    PlanPdf::Request.new(from: starts_on, to: ends_on, include: content)
  end

  # «plan-carla-nunez-2026-12-14.pdf»
  def filename
    "#{[ 'plan', coach_client.client&.name.to_s.parameterize.presence, starts_on.iso8601 ].compact.join('-')}.pdf"
  end

  # Conditional on the status: a finished export never changes.
  def fail!(code)
    now = Time.current
    self.class.unfinished.where(id: id).update_all(status: "failed", error_code: code, finished_at: now, updated_at: now)
    reload
  end
end
