# frozen_string_literal: true

module Backoffice
  module Panel
    # The block editor's form (NUTRI-051): turns the submitted form into the
    # arguments of Blocks::SaveBlock and, when saving fails, rebuilds the
    # submitted rows (unsaved, never trusted) so the editor shows the user's
    # draft again. Also the shared lookups of the editors and pickers.
    #
    # Rows arrive as `block[exercises][][exercise_id]`, `[sets]`… or
    # `block[slots][][child_block_id]`, `[day_offset]`; the DOM order is the
    # order (the service renumbers positions). The form always carries the
    # whole block, so a missing list means «no rows», not «keep them».
    module BlockEditorForm
      extend ActiveSupport::Concern

      ATTRIBUTES = %i[kind name description sport session_type status tags].freeze
      EXERCISE_COLUMNS = %w[exercise_id sets reps rest_seconds rounds distance_m intensity notes].freeze
      EXERCISE_FIELDS = [ *EXERCISE_COLUMNS.map(&:to_sym), :duration, :duration_unit, { metrics: {} } ].freeze
      SLOT_FIELDS = %i[child_block_id day_offset].freeze

      included do
        helper_method :library_policy, :block_length_days
      end

      private

      def context(item = nil, status: nil)
        LibraryItemPolicy::Context.new(organization: current_organization, item: item, status: status)
      end

      def library_policy(record)
        LibraryItemPolicy.new(current_coach, record)
      end

      # Anything that isn't an object counts as an empty form.
      def block_body
        value = params[:block]
        value.is_a?(ActionController::Parameters) ? value : ActionController::Parameters.new
      end

      # Only the keys the form sent: a missing `status` or `sport` keeps the
      # stored value. Tags come as one comma-separated text.
      def block_attributes
        @block_attributes ||= begin
          permitted = block_body.permit(*ATTRIBUTES).to_h.symbolize_keys
          permitted[:tags] = permitted[:tags].to_s.split(",").map(&:strip).compact_blank if permitted.key?(:tags)
          %i[sport session_type description].each do |key|
            permitted[key] = permitted[key].presence if permitted.key?(key)
          end
          permitted
        end
      end

      def block_items(kind)
        kind == "training_session" ? { exercises: exercise_rows } : { slots: slot_rows }
      end

      def exercise_rows
        @exercise_rows ||= submitted_rows(:exercises) { |row| exercise_row(row) }
      end

      def slot_rows
        @slot_rows ||= submitted_rows(:slots) { |row| row.permit(*SLOT_FIELDS).to_h }
      end

      # Malformed entries (a scalar, a list that isn't one) are passed as
      # sent so the service rejects them (422).
      def submitted_rows(key)
        value = block_body[key]
        return [] if value.nil?
        return [ value ] unless value.is_a?(Array)

        value.map { |row| row.is_a?(ActionController::Parameters) ? yield(row) : row }
      end

      # Blank inputs are dropped; the duration comes in the row's unit and is
      # stored in seconds; metric values that look like numbers are numbers.
      def exercise_row(row)
        permitted = row.permit(*EXERCISE_FIELDS).to_h
        values = permitted.slice(*EXERCISE_COLUMNS).transform_values { |value| value.is_a?(String) ? value.strip : value }
        values = values.compact_blank
        unit = BlocksHelper::DURATION_UNITS.include?(permitted["duration_unit"]) ? permitted["duration_unit"] : "minutes"
        duration = BlocksHelper.duration_seconds(permitted["duration"], unit)
        values["duration_seconds"] = duration unless duration.nil?
        values["metrics"] = metrics_of(permitted["metrics"])
        values
      end

      def metrics_of(metrics)
        return {} unless metrics.is_a?(Hash)

        metrics.each_with_object({}) do |(key, value), result|
          value = value.to_s.strip
          next if value.empty?

          result[key] = BlocksHelper::TEXT_METRICS.include?(key) ? value : number_or_text(value)
        end
      end

      def number_or_text(value)
        Integer(value, 10, exception: false) || Float(value.tr(",", "."), exception: false) || value
      end

      # The submitted exercise rows as unsaved BlockExercise objects; a row
      # whose exercise isn't in the organization's library is not shown.
      def draft_exercise_rows
        rows = exercise_rows.grep(Hash)
        exercises = Exercise.library_for(current_organization)
                            .where(id: rows.map { |row| row["exercise_id"].to_s.downcase }).index_by(&:id)
        rows.filter_map do |row|
          exercise = exercises[row["exercise_id"].to_s.downcase]
          next unless exercise

          BlockExercise.new(row.except("exercise_id").merge(exercise: exercise))
        end
      end

      # The submitted slots as unsaved BlockSlot objects; a child that isn't
      # a training block of the organization is not shown (the editors only
      # label training kinds; the error message still names it).
      def draft_slots
        rows = slot_rows.grep(Hash)
        children = Block.where(organization_id: current_organization.id, kind: Block::TRAINING_KINDS)
                        .where(id: rows.map { |row| row["child_block_id"].to_s.downcase }).index_by(&:id)
        rows.filter_map do |row|
          child = children[row["child_block_id"].to_s.downcase]
          next unless child

          BlockSlot.new(child_block: child, day_offset: Integer(row["day_offset"].to_s, 10, exception: false) || 0)
        end
      end

      # Days the block spans (session 1, week 7, program its children);
      # nil for a broken tree.
      def block_length_days(block)
        @block_lengths ||= {}
        @block_lengths.fetch(block.id) do
          @block_lengths[block.id] =
            case block.kind
            when "training_session" then 1
            when "training_week" then BlockSlot::DAYS_IN_WEEK
            else Blocks::Schedule.new(Blocks::TreeQuery.call(block)).length_days
            end
        rescue Blocks::Schedule::TooDeep
          @block_lengths[block.id] = nil
        end
      end
    end
  end
end
