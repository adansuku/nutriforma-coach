# frozen_string_literal: true

# NUTRI-075: staff in support mode invite members on the owner's behalf with
# no User as the inviter (the support event keeps the admin). Reversible and
# without data changes: existing rows all have an inviter.
class AllowNullInvitationsInvitedBy < ActiveRecord::Migration[8.0]
  def change
    change_column_null :invitations, :invited_by_id, true
  end
end
