# frozen_string_literal: true

module Catalog
  # A db/catalog file that can't be loaded (NUTRI-114). The message names the
  # file and the entry (its name or key) for whoever edits the content; it is
  # task output, never shown to a user.
  class InvalidContent < StandardError
    def initialize(file:, message:, key: nil)
      super([ file, key, message ].compact.join(": "))
    end
  end
end
