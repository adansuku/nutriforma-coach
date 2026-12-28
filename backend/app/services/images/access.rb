# frozen_string_literal: true

module Images
  # Who may generate, approve or discard AI images of a library item
  # (NUTRI-058). `actor` is a User, a SupportActor (staff in support mode, who
  # acts as owner of one organization) or an Admin (staff: the global catalog
  # only).
  #   - generate: the `generate_ai` cell of the permission matrix (an
  #     assistant only for drafts, like the AI drafts of NUTRI-055);
  #   - review (approve/discard): whoever may update that item
  #     (LibraryItemPolicy#update?), so an assistant never replaces the image
  #     of a published item and nobody touches a global item but staff.
  # An item of another organization is never reachable: the actor has no role
  # there.
  module Access
    module_function

    # :all, :draft or nil: which items of `organization` the actor may
    # generate images for (nil organization: the global catalog, staff only).
    def generate_reach(actor, organization)
      return (organization.nil? ? :all : nil) if actor.is_a?(Admin)
      return if organization.nil?

      reach = Organizations::PermissionMatrix.scope_for(actor.role_in(organization), :generate_ai)
      reach if %i[all draft].include?(reach)
    end

    def can_generate?(actor, item)
      case generate_reach(actor, item.organization)
      when :all then true
      when :draft then item.status == "draft"
      else false
      end
    end

    def can_review?(actor, item)
      return item.global? if actor.is_a?(Admin)
      return false if item.global?

      context = LibraryItemPolicy::Context.new(organization: item.organization, item: item)
      LibraryItemPolicy.new(actor, context).update?
    end
  end
end
