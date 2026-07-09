# frozen_string_literal: true

# Body measurements and progress photos.
# See docs/02-datos/esquema-bd.md → MEASUREMENT.
class Measurement < ApplicationRecord
  belongs_to :user

  validates :date, presence: true
end
