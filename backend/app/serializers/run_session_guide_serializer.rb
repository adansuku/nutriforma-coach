# frozen_string_literal: true

# `sessions[].guide` of a training plan (NUTRI-107): picks the engine runs that
# need one and words Rules::RunSessionGuide's data via i18n. One instance per
# plan: the athlete's level and goal phases are loaded once, and only if some
# session needs them.
class RunSessionGuideSerializer
  def initialize(plan)
    @plan = plan
  end

  # `date` is the session's calendar date; nil (legacy plan) means today.
  # Nil for a coach's session, a non-run, one with exercises or no duration.
  def call(session, date:)
    return unless guidable?(session)

    guide = Rules::RunSessionGuide.new(
      type: session.type, duration_minutes: session.duration_minutes,
      level: profile&.level, phase_type: phase_type_on(date || Time.zone.today)
    ).call
    guide && serialize(guide)
  end

  private

  def guidable?(session)
    session.origin == "engine" && Rules::RunSessionGuide::TYPES.include?(session.type) &&
      session.session_exercises.empty?
  end

  def profile
    return @profile if defined?(@profile)

    @profile = @plan.user.profile
  end

  # Same phase rule as ProcessCheckin#current_phase, for the session's date.
  def phase_type_on(date)
    phases.find { |p| p.starts_on && p.ends_on && date.between?(p.starts_on, p.ends_on) }&.phase_type
  end

  def phases
    @phases ||= profile&.goals&.find_by(status: "active")&.phases.to_a
  end

  def serialize(guide)
    {
      kind: guide.kind,
      provisional: true,
      summary: t("summary.#{guide.format}"),
      intensity: intensity(guide),
      blocks: guide.blocks.map { |block| block(block, guide) }
    }
  end

  def intensity(guide)
    {
      label: t("intensity.#{guide.format}.label"),
      zone: "Z#{guide.zone}",
      rpe_min: guide.rpe_min,
      rpe_max: guide.rpe_max,
      description: t("intensity.#{guide.format}.description")
    }
  end

  def block(block, guide)
    description = block.key == "main" ? main_description(block, guide) : t("blocks.#{block.key}.description")
    { key: block.key, title: t("blocks.#{block.key}.title"), minutes: block.minutes, description: }
  end

  def main_description(block, guide)
    text = t("blocks.main.#{guide.format}", zone: guide.zone, **main_values(block, guide))
    return text if block.easy_minutes.zero?

    "#{text} #{t('blocks.main.remainder', count: block.easy_minutes)}"
  end

  def main_values(block, guide)
    case guide.format
    when "tempo" then { duration: minutes(block.minutes - block.easy_minutes) }
    when "intervals"
      { reps: t("reps", count: block.reps), work: minutes(block.work_minutes),
        recovery: minutes(block.recovery_minutes) }
    else {}
    end
  end

  def minutes(count)
    t("minutes", count:)
  end

  def t(key, **)
    I18n.t("run_guide.#{key}", **)
  end
end
