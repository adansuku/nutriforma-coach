# frozen_string_literal: true

# `Exercise#sport` / `Profile#sport` validate against the `sports` table
# (NUTRI-049). The test DB is loaded from schema.rb, which doesn't carry the
# migration's base rows, so the catalog is synced once per run — outside any
# example transaction, like the vocabulary it is. Idempotent upsert.
RSpec.configure do |config|
  config.before(:suite) { SportCatalog.sync! }
end
