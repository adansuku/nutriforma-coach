# frozen_string_literal: true

module Calendar
  # A session to write on a date (NUTRI-048): the Session columns it
  # brings (type, name, sport, notes, source_block_id…) and its exercises
  # (SessionExercise columns, in order). Calendar::Writer adds the plan,
  # day, position, origin and operation.
  SessionDraft = Data.define(:date, :attributes, :exercises)
end
