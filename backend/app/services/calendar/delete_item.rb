# frozen_string_literal: true

module Calendar
  # Deletes a session (with its exercises) or a meal of a client's plan
  # (NUTRI-048). A point edit: not an operation, not undoable. An item the
  # client completed is history and can't be deleted.
  # Errors: ActiveRecord::RecordNotFound (link of another organization or
  # item of another user); Calendar::Error client_not_active, completed_item.
  class DeleteItem
    include ClientLock

    def initialize(organization:, coach_client:, item:)
      @organization = organization
      @coach_client = coach_client
      @item = item
    end

    def call
      ensure_client!(@organization, @coach_client)
      plan = @item.is_a?(Session) ? @item.training_plan : @item.nutrition_plan
      raise ActiveRecord::RecordNotFound unless plan.user_id == @coach_client.client_id

      kind = @item.is_a?(Session) ? "session" : "meal"
      raise Error, :completed_item if Completion.exists?(user_id: plan.user_id, kind: kind, entity_id: @item.id)

      @item.destroy!
    end
  end
end
