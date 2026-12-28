# frozen_string_literal: true

module Blocks
  # Raised by Blocks::SaveBlock.update when the client edited an older
  # `version` of the block than the stored one (optimistic lock, NUTRI-046).
  # The controller maps it to 409 with `errors.blocks.stale_version`;
  # `current_version` lets it tell the client what to reload.
  class StaleVersion < StandardError
    attr_reader :current_version

    def initialize(current_version)
      @current_version = current_version
      super(I18n.t("errors.blocks.stale_version"))
    end
  end
end
