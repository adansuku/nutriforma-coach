# frozen_string_literal: true

# Organizations list for the backoffice (NUTRI-043): optional name search,
# member count and the first owner's email, in one query (no N+1).
class BackofficeOrganizationsQuery
  OWNER_EMAIL_SQL = <<~SQL.squish
    (SELECT users.email FROM memberships owner_memberships
       INNER JOIN users ON users.id = owner_memberships.user_id
     WHERE owner_memberships.organization_id = organizations.id
       AND owner_memberships.role = 'owner'
     ORDER BY owner_memberships.created_at
     LIMIT 1) AS owner_email
  SQL

  MEMBERS_COUNT_SQL = <<~SQL.squish
    (SELECT COUNT(*) FROM memberships counted
     WHERE counted.organization_id = organizations.id) AS members_count
  SQL

  def call(term: nil)
    scope = Organization.select("organizations.*", MEMBERS_COUNT_SQL, OWNER_EMAIL_SQL)
    scope = scope.search(term) if term.present?
    scope.order(created_at: :desc)
  end
end
