# frozen_string_literal: true

module PlanPdf
  # A piece of a day (NUTRI-039): the height that must stay together at its
  # start and how to draw it.
  Block = Data.define(:lead_height, :drawing) do
    def draw = drawing.call
  end
end
