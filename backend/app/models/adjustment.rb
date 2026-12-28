# frozen_string_literal: true

# Record of what the rules engine changed after a check-in (for history and
# debugging). See docs/02-datos/esquema-bd.md → ADJUSTMENT.
class Adjustment < ApplicationRecord
  belongs_to :checkin
end
