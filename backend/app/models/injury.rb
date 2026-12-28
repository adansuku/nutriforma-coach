# frozen_string_literal: true

# User injuries or limitations. Constrain exercise selection.
# See docs/02-datos/esquema-bd.md → INJURY.
class Injury < ApplicationRecord
  belongs_to :profile

  validates :area, presence: true
end
