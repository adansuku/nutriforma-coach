# Prints the link of a password reset email (NUTRI-033). Run by reset-link.mjs
# with `rails runner - <email>`: the raw token only exists in the email, so a
# real one is rendered and read from this process' in-memory deliveries. Nothing
# of this is in the app, and it only takes the suite's own accounts.
email = ARGV.fetch(0)
abort "only for development and test" unless Rails.env.local?
abort "not an e2e account: #{email}" unless email.match?(/\Ae2e\..+@e2e\.nutriforma\.test\z/)

ActionMailer::Base.delivery_method = :test
# Straight from the model, without the job's cooldown: in development the worker
# may have just sent its own email. The last link is the valid one.
User.find_by!(email: email).send_reset_password_instructions
puts ActionMailer::Base.deliveries.last.text_part.decoded[%r{https?://\S+/reset-password\?\S+}]
