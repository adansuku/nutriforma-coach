# frozen_string_literal: true

# An assistant of the organization assigned to a client (NUTRI-044): the
# assistant sees only the clients assigned here.
class CoachClientAssistant < ApplicationRecord
  belongs_to :coach_client
  belongs_to :assistant, class_name: "User", inverse_of: :client_assignments

  validates :assistant_id, uniqueness: { scope: :coach_client_id }
end
