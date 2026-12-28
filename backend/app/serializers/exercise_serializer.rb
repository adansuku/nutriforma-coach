# frozen_string_literal: true

# Serializer for an exercise (docs/03-api → /exercises).
class ExerciseSerializer
  FIELDS = %i[id name type muscle_group equipment sport level metrics video_url image_url].freeze

  def self.call(exercise)
    FIELDS.index_with { |field| exercise.public_send(field) }
  end

  # The detail view adds the how-to steps.
  def self.detail(exercise)
    call(exercise).merge(instructions: exercise.instructions)
  end
end
