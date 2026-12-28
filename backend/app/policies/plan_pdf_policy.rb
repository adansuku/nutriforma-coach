# frozen_string_literal: true

# The PDF of the signed-in athlete's plan (NUTRI-039). `record` is the user
# whose plan is printed: only their own (coaches export from the panel,
# ClientCalendarPolicy).
class PlanPdfPolicy < ApplicationPolicy
  def show?
    record.id == user.id
  end
end
