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
