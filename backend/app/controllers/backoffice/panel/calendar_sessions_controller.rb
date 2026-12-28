# frozen_string_literal: true

module Backoffice
  module Panel
    # Point edit of a session of a client's calendar (NUTRI-053), a page of
    # its own (the exercise list needs room):
    #   GET    …/calendar/sessions/:id/edit           the editor
    #   PATCH  …/calendar/sessions/:id                Calendar::EditSession
    #   DELETE …/calendar/sessions/:id                Calendar::DeleteItem
    #   POST   …/calendar/sessions/:id/save_as_block  Blocks::SaveFromSession → the block's editor
    # The form reuses the training block editor (block_editor_controller.js,
    # its exercise rows and picker), so its fields are `block[...]`: name,
    # type, sport, duration_minutes, notes and `block[exercises][]` rows
    # (the whole list, which replaces the stored one; parsed by
    # BlockEditorForm, an RPE goes to its column as Calendar::BlockCopy
    # does). Not undoable; the block it came from is never touched. A
    # refused edit (Calendar::Error, invalid row) re-renders the page with
    # the submitted rows (422); a refused delete goes back to the calendar
    # with the alert. Writes need assign_plans, an active link and the
    # engine off.
    class CalendarSessionsController < BaseController
      include ClientCalendarScope
      include CalendarItemEditing
      include BlockEditorForm

      SESSION_ATTRIBUTES = %w[name type sport duration_minutes notes allow_substitutions].freeze

      before_action :authorize_write!, :ensure_active_client!, :refuse_engine_plans!
      before_action :load_session

      def edit
        render_editor(rows: stored_rows)
      end

      def update
        edited = Calendar::EditSession.new(organization: current_organization, coach_client: coach_client,
                                           session: @calendar_record, attributes: session_attributes,
                                           exercises: service_rows).call
        audit_resource(edited)
        redirect_to calendar_return_path, status: :see_other,
                                          notice: t("backoffice.panel.calendar.flash.session_saved",
                                                    name: helpers.panel_session_label(edited))
      rescue Calendar::Error => e
        render_draft([ e.message ])
      rescue ActiveRecord::RecordInvalid => e
        render_draft(row_errors(e.record))
      end

      def destroy
        name = helpers.panel_session_label(@calendar_record)
        Calendar::DeleteItem.new(organization: current_organization, coach_client: coach_client, item: @calendar_record).call
        audit_resource(@calendar_record)
        redirect_to calendar_return_path, status: :see_other,
                                          notice: t("backoffice.panel.calendar.flash.session_deleted", name: name)
      end

      def save_as_block
        authorize context(nil, status: "draft"), :create?
        block = Blocks::SaveFromSession.call(organization: current_organization, user: panel_author, session: @calendar_record,
                                             attributes: { name: params[:name].to_s.strip, status: "draft" })
        audit_resource(block, action: :create)
        redirect_to edit_backoffice_panel_block_path(block), status: :see_other,
                                                            notice: t("backoffice.panel.calendar.flash.block_saved", name: block.name)
      rescue ActiveRecord::RecordInvalid => e
        skip_support_audit!
        redirect_to edit_backoffice_panel_client_calendar_session_path(coach_client, @calendar_record, calendar_return_params),
                    status: :see_other, alert: row_errors(e.record).to_sentence
      end

      private

      def load_session
        @calendar_record = calendar_item("session")
      end

      # Only the keys the form sent; blank inputs clear the column.
      def session_attributes
        block_body.permit(*SESSION_ATTRIBUTES).to_h.transform_values { |value| value.to_s.strip.presence }
      end

      # The submitted rows for the service: a numeric metrics.rpe also
      # fills the session exercise's `rpe` column.
      def service_rows
        exercise_rows.map do |row|
          next row unless row.is_a?(Hash)

          rpe = row["metrics"].is_a?(Hash) ? row["metrics"]["rpe"] : nil
          rpe.is_a?(Numeric) ? row.merge("rpe" => rpe.round) : row
        end
      end

      # The stored exercises as editor rows (unsaved BlockExercise objects,
      # the block editor's row model); the RPE column shows as metrics.rpe.
      def stored_rows
        @calendar_record.session_exercises.includes(:exercise).order(:position).map do |row|
          metrics = row.metrics.is_a?(Hash) ? row.metrics : {}
          metrics = metrics.merge("rpe" => row.rpe) if row.rpe && !metrics.key?("rpe")
          BlockExercise.new(exercise: row.exercise, sets: row.sets, reps: row.reps, rest_seconds: row.rest_seconds,
                            rounds: row.rounds, duration_seconds: row.duration_seconds, distance_m: row.distance_m,
                            intensity: row.intensity, notes: row.notes, metrics: metrics)
        end
      end

      def render_draft(errors)
        skip_support_audit!
        @calendar_record.assign_attributes(session_attributes)
        render_editor(rows: draft_exercise_rows, errors: errors, status: :unprocessable_content)
      end

      def row_errors(record)
        item = record.exercise&.name if record.is_a?(SessionExercise) || record.is_a?(BlockExercise)
        messages = record.errors.full_messages
        return messages if item.blank?

        messages.map { |message| t("backoffice.panel.blocks.editor.row_error", item: item, message: message) }
      end

      def render_editor(rows:, errors: [], status: :ok)
        @rows = rows
        @errors = errors
        @sports = Sport.active.ordered.to_a
        @feedback = SessionFeedback.find_by(user_id: coach_client.client_id, session_id: @calendar_record.id)
        render :edit, status: status
      end
    end
  end
end
