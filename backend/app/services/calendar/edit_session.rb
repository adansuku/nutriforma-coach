# frozen_string_literal: true

module Calendar
  # Point edit of a session of a client's plan (NUTRI-048). Not an operation
  # (not undoable) and never touches the block it came from; the row keeps
  # its `origin` and `source_block_id` (trace of where it came from).
  #
  #   attributes → any of name, type (Session::ALL_TYPES), duration_minutes,
  #                notes, sport (a catalog sport), allow_substitutions;
  #   exercises  → nil keeps them; an Array replaces the whole list with
  #                rows { exercise_id, sets, reps, rpe, rest_seconds,
  #                duration_seconds, distance_m, intensity, rounds, notes,
  #                metrics }, in order. An exercise must be in the
  #                organization's library (published global or its own).
  # → the session, reloaded.
  # Errors: ActiveRecord::RecordNotFound (link of another organization or
  # session of another user), ActiveRecord::RecordInvalid (column rules),
  # Calendar::Error client_not_active, invalid_sport, invalid_exercises,
  # exercise_not_available.
  class EditSession
    include ClientLock

    ATTRIBUTES = %i[name type duration_minutes notes sport allow_substitutions].freeze
    EXERCISE_FIELDS = %i[exercise_id sets reps rpe rest_seconds duration_seconds distance_m intensity rounds notes
                         metrics].freeze

    def initialize(organization:, coach_client:, session:, attributes: {}, exercises: nil)
      @organization = organization
      @coach_client = coach_client
      @session = session
      @attributes = attributes.to_h.symbolize_keys.slice(*ATTRIBUTES)
      @exercises = exercises
    end

    def call
      ensure_client!(@organization, @coach_client)
      raise ActiveRecord::RecordNotFound unless @session.training_plan.user_id == @coach_client.client_id

      check_sport!
      rows = exercise_rows
      ActiveRecord::Base.transaction do
        @session.update!(@attributes) if @attributes.any?
        replace_exercises(rows) if rows
      end
      notify_client
      @session.reload
    end

    private

    # NUTRI-059: at most one notice per session and hour (point edits come in bursts).
    def notify_client
      Notify::ToClient.call(link: @coach_client, kind: "plan_updated",
                            dedupe_key: "plan_updated:session:#{@session.id}:#{Time.current.to_i / 3600}")
    end

    def check_sport!
      return unless @attributes.key?(:sport)

      @attributes[:sport] = @attributes[:sport].presence
      raise Error, :invalid_sport if @attributes[:sport] && !Sport.keys.include?(@attributes[:sport].to_s)
    end

    def exercise_rows
      return nil if @exercises.nil?
      raise Error, :invalid_exercises unless @exercises.is_a?(Array) && @exercises.all?(Hash)

      rows = @exercises.map { |row| row.symbolize_keys.slice(*EXERCISE_FIELDS) }
      ids = rows.map { |row| row[:exercise_id].to_s }
      available = Exercise.library_for(@organization).where(id: ids.uniq).pluck(:id)
      raise Error, :exercise_not_available unless (ids - available).empty?

      rows.each_with_index.map { |row, index| { metrics: {} }.merge(row.compact).merge(position: index) }
    end

    def replace_exercises(rows)
      SessionExercise.where(session_id: @session.id).delete_all
      @session.session_exercises.reset
      rows.each { |row| @session.session_exercises.create!(row) }
    end
  end
end
