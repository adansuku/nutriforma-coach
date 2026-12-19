# frozen_string_literal: true

# Idempotent seeds. Run with `bin/rails db:seed`.

# Development-only admin so the Avo panel can be accessed locally.
# NEVER create default admins in production — they must be provisioned
# out-of-band (rake task, console, or manual insert with a strong password).
if Rails.env.development?
  admin = Admin.find_or_initialize_by(email: "admin@nutriforma.dev")
  admin.password = "adminpass123"
  admin.name = "Dev Admin"
  admin.role = "superadmin"
  admin.save!
  puts "Seeded dev admin: #{admin.email} (password: adminpass123)"
end

# Base catalog (foods, exercises, recipes) — seeded in every environment
# except test, so the plan generator has candidates wherever db:seed runs.
# The test DB must stay empty: `db:prepare` seeds a freshly created database
# (as in CI), and catalog rows would leak into every example. Specs that need
# the real catalog invoke `catalog:seed` inside their own transaction.
# Guarded in case this file is ever loaded outside a Rake context (rake tasks
# are only defined after Rails.application.load_tasks).
unless Rails.env.test?
  Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:seed")
  Rake::Task["catalog:seed"].invoke
  # Internal team manual (NUTRI-040): only creates the missing entries.
  Rake::Task["manual:seed"].invoke
end
