# frozen_string_literal: true

# Who acts in the coach panel when Nutriforma staff open an organization in
# support mode (NUTRI-075): the Admin, with the `owner` role in that one
# organization and none anywhere else. Pundit policies receive it in place
# of a User (same `role_in`/`organization_roles` interface), so the
# permission matrix applies unchanged. Never persisted: no membership and no
# User row exist for it. `id` is nil, so nothing is ever "theirs" (favorites,
# "mine" filters, own clients) and anything written gets a null author.
SupportActor = Data.define(:admin, :organization) do
  # Provisional (context/decisions/staff-support-mode-actor.md): staff support has the owner's rights.
  const_set(:ROLE, "owner")

  def id
    nil
  end

  def support?
    true
  end

  def role_in(other)
    other && other.id == organization.id ? self.class::ROLE : nil
  end

  # [[organization_id, role]] as User#organization_roles.
  def organization_roles
    [ [ organization.id, self.class::ROLE ] ]
  end

  def name
    admin.name
  end

  def email
    admin.email
  end
end
