# frozen_string_literal: true

# Prescription of an exercise within a session (N-N join).
# See docs/02-datos/esquema-bd.md → SESSION_EXERCISE.
class SessionExercise < ApplicationRecord
  belongs_to :session
  belongs_to :exercise
end
