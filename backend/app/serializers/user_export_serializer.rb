# frozen_string_literal: true

# Full personal-data dump of one user (GDPR portability, NUTRI-034): the
# account, profile and everything the user generated. Records are dumped
# with their own columns; secrets (password hash, tokens, jti, invitation
# codes) never leave.
# Catalog items (exercises, recipes) are referenced by id and name only.
class UserExportSerializer
  USER_FIELDS = %i[id email name role subscription consented_at disclaimer_version disclaimer_accepted_at
                   created_at].freeze

  def self.call(user, exported_at: Time.current)
    {
      exported_at: exported_at.iso8601,
      user: user.slice(*USER_FIELDS).symbolize_keys,
      profile: profile(user.profile),
      training_plans: user.training_plans.includes(sessions: { session_exercises: :exercise }).map { |p| training_plan(p) },
      nutrition_plans: user.nutrition_plans.includes(meals: :recipe).map { |p| nutrition_plan(p) },
      checkins: rows(user.checkins.includes(:adjustment, :review).order(:week)) { |c| checkin(c) },
      measurements: rows(user.measurements.order(:date)),
      substitutions: rows(user.substitutions.order(:created_at)),
      completions: rows(user.completions.order(:completed_at)),
      session_feedbacks: rows(user.session_feedbacks.order(:created_at)),
      memberships: rows(user.memberships.includes(:organization)) { |m| m.attributes.merge("organization_name" => m.organization.name) },
      coach_links: rows(user.coach_links.order(:created_at)) { |link| link.attributes.except("code") },
      messages: rows(messages(user)) { |m| m.attributes.merge("sent_by_me" => m.sender_id == user.id) },
      notices: rows(user.notices.order(:created_at)) { |n| n.attributes.except("dedupe_key") },
      notification_preferences: rows(user.notification_preferences.order(:kind, :channel)),
      library_favorites: rows(user.library_favorites.order(:created_at))
    }
  end

  def self.rows(scope)
    scope.map { |record| block_given? ? yield(record) : record.attributes }
  end

  def self.profile(profile)
    return nil unless profile

    profile.attributes.merge(
      injuries: rows(profile.injuries),
      goals: profile.goals.includes(:phases).map { |g| g.attributes.merge(phases: rows(g.phases)) }
    )
  end

  # The coach's decision as the athlete sees it: a pending proposal of the
  # engine is the coach's work in progress, not shown (CheckinReviewSerializer).
  def self.checkin(checkin)
    review = checkin.review if CheckinReview::DECIDED_STATUSES.include?(checkin.review&.status)
    checkin.attributes.merge("adjustment" => checkin.adjustment&.attributes,
                             "review" => review&.slice(:status, :comment, :decided_at))
  end

  # What the user wrote anywhere, plus what their coaches wrote to them.
  def self.messages(user)
    own_threads = Conversation.where(coach_client_id: user.coach_links.select(:id))
    Message.where(sender_id: user.id).or(Message.where(conversation_id: own_threads.select(:id))).order(:created_at, :id)
  end

  def self.training_plan(plan)
    plan.attributes.merge(sessions: plan.sessions.map do |session|
      session.attributes.merge(session_exercises: session.session_exercises.map do |se|
        se.attributes.merge(exercise_name: se.exercise&.name)
      end)
    end)
  end

  def self.nutrition_plan(plan)
    plan.attributes.merge(meals: plan.meals.map { |m| m.attributes.merge(recipe_name: m.recipe&.name) })
  end
  private_class_method :rows, :profile, :checkin, :messages, :training_plan, :nutrition_plan
end
