# frozen_string_literal: true

module Organizations
  # The single source of truth for "who can do what" inside a coach
  # organization (NUTRI-043). Pure Ruby: no Rails, no DB. Pundit policies
  # read it through the current user's membership role; later tickets
  # (library, blocks, plans, AI, client data) reuse the same cells.
  #
  # PROVISIONAL: this is the documented default of
  # docs/11-plataforma-entrenador/vision.md §Actores y permisos, pending
  # validation with real coaches. Change a cell here (and its spec), never
  # in a policy.
  #
  # Each cell is the *reach* of the permission:
  #   :all        - everything in the organization
  #   :own        - only what the user owns (their clients, their content,
  #                 or, for an athlete, their own data)
  #   :assigned   - only the clients assigned to the user
  #   :draft      - may create/edit, but only as drafts
  #   :read_only  - may read the assigned clients' data, never write
  #   false       - not allowed
  class PermissionMatrix
    ROLES = %i[owner coach assistant athlete].freeze

    # rubocop:disable Layout/HashAlignment
    MATRIX = {
      # Invite / remove members, change their roles
      manage_members:         { owner: :all, coach: false, assistant: false,      athlete: false },
      # Image styles and the organization's AI settings
      configure_organization: { owner: :all, coach: false, assistant: false,      athlete: false },
      # See the organization's clients
      view_clients:           { owner: :all, coach: :own,  assistant: :assigned,  athlete: false },
      # Invite clients
      invite_clients:         { owner: :all, coach: :all,  assistant: false,      athlete: false },
      # Create or edit the library (exercises, recipes, blocks)
      edit_library:           { owner: :all, coach: :all,  assistant: :draft,     athlete: false },
      # Publish to the library and delete from it
      publish_library:        { owner: :all, coach: :own,  assistant: false,      athlete: false },
      # Assign or edit a client's plan
      assign_plans:           { owner: :all, coach: :own,  assistant: false,      athlete: false },
      # Generate with AI (text and image)
      generate_ai:            { owner: :all, coach: :all,  assistant: :draft,     athlete: false },
      # See a client's check-ins, progress and messages
      view_client_data:       { owner: :all, coach: :own,  assistant: :read_only, athlete: :own },
      # Move a client to another coach of the organization (NUTRI-044)
      reassign_clients:       { owner: :all, coach: false, assistant: false,      athlete: false }
    }.freeze
    # rubocop:enable Layout/HashAlignment

    ACTIONS = MATRIX.keys.freeze

    class UnknownAction < ArgumentError; end

    class << self
      # Reach of `action` for `role`. An unknown or missing role (e.g. a user
      # who is not a member) gets false; an unknown action raises, so a typo
      # in a policy fails loudly instead of silently denying.
      def scope_for(role, action)
        row = MATRIX.fetch(action.to_sym) { raise UnknownAction, "unknown permission action: #{action.inspect}" }
        return false if role.nil?

        row.fetch(role.to_sym, false)
      end

      def allowed?(role, action)
        scope_for(role, action) != false
      end
    end
  end
end
