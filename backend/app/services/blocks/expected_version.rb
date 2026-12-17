# frozen_string_literal: true

module Blocks
  # Optimistic lock of a block (NUTRI-046, shared with NUTRI-047's scaling):
  # the version the client edited must be the stored one. Call it on a row
  # reloaded with a lock. A blank `expected` skips the check; a value that
  # isn't an integer raises ActiveRecord::RecordInvalid (`version` error);
  # a different one raises Blocks::StaleVersion (→ 409).
  module ExpectedVersion
    module_function

    def check!(block, expected)
      return if expected.nil? || expected.to_s.empty?

      version = Integer(expected.to_s, 10, exception: false)
      if version.nil?
        block.errors.add(:version, :invalid)
        raise ActiveRecord::RecordInvalid, block
      end
      raise StaleVersion, block.version if version != block.version
    end
  end
end
