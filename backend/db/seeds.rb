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

# Base catalog (foods, exercises, recipes) — always seeded, not dev-only, so
# the plan generator has candidates in any environment that runs db:seed.
# Guarded in case this file is ever loaded outside a Rake context (rake tasks
# are only defined after Rails.application.load_tasks).
Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:seed")
Rake::Task["catalog:seed"].invoke
