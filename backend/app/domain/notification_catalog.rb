# frozen_string_literal: true

# Kinds and channels of notifications and their defaults (NUTRI-059). Pure
# PORO: the single place that says what exists and what is on by default.
# docs/11-plataforma-entrenador/vision.md → Notificaciones.
module NotificationCatalog
  CHANNELS = %w[in_app email push].freeze

  # Notices of the athlete: NUTRI-029 ones plus the coach's actions (NUTRI-059).
  ATHLETE_KINDS = %w[
    plan_generated checkin_processed checkin_in_review checkin_reviewed
    plan_adjusted_injury checkin_pending plan_assigned plan_updated coach_comment message_new
  ].freeze

  # Notices of the coach. `message_new` is emitted by Messages::Send (NUTRI-060);
  # `generation_done` by Ai::RunGeneration when an AI generation finishes (NUTRI-055);
  # `plan_export_ready` by PlanExportJob when a long PDF is ready (NUTRI-039).
  COACH_KINDS = %w[
    checkin_received session_completed session_skipped injury_reported client_inactive
    invitation_accepted message_new generation_done plan_export_ready
  ].freeze

  # Preference-only kind: the daily email summary of the coach (email channel).
  DIGEST_KIND = "daily_digest"

  # Kinds that are stored as Notice rows.
  NOTICE_KINDS = (ATHLETE_KINDS + COACH_KINDS).uniq.freeze

  # Kinds a user can set preferences for.
  ALL_KINDS = (NOTICE_KINDS + [ DIGEST_KIND ]).freeze

  # Athlete kinds that also go by email out of the box.
  ATHLETE_EMAIL_KINDS = %w[plan_assigned coach_comment message_new].freeze
  COACH_ONLY_KINDS = (COACH_KINDS - ATHLETE_KINDS).freeze
  # Coach kinds that stay in the panel unless the coach asks for the email: the
  # coach is there, waiting for the file.
  COACH_QUIET_KINDS = %w[plan_export_ready].freeze

  def self.athlete_kinds
    ATHLETE_KINDS
  end

  # Coach kinds, with the digest.
  def self.coach_kinds
    COACH_KINDS + [ DIGEST_KIND ]
  end

  def self.kind?(kind)
    ALL_KINDS.include?(kind.to_s)
  end

  def self.channel?(channel)
    CHANNELS.include?(channel.to_s)
  end

  # Default of a kind on a channel when the user has no stored preference:
  # in-app on; email on for coach kinds (COACH_QUIET_KINDS aside), the digest
  # and the athlete kinds in ATHLETE_EMAIL_KINDS; push off.
  def self.default(kind, channel)
    kind = kind.to_s
    case channel.to_s
    when "in_app" then kind != DIGEST_KIND
    when "email" then email_by_default?(kind)
    else false
    end
  end

  def self.email_by_default?(kind)
    kind == DIGEST_KIND || ATHLETE_EMAIL_KINDS.include?(kind) || (COACH_ONLY_KINDS - COACH_QUIET_KINDS).include?(kind)
  end
  private_class_method :email_by_default?
end
