# frozen_string_literal: true

module Backoffice
  # Navigation of the shared backoffice shell (NUTRI-073). The items depend
  # on who is signed in (`backoffice_area`): staff see the catalog and users,
  # organization members see the coach panel. Each item is a Hash with
  # :key, :path, :label, :active, :coming_soon, :badge and :badge_label
  # (accessible name when the badge matters).
  module NavHelper
    # Stroke icons (24x24 viewBox), drawn inline so they inherit currentColor.
    ICONS = {
      home: '<path d="M3 11l9-8 9 8"/><path d="M5 10v9a1 1 0 0 0 1 1h4v-6h4v6h4a1 1 0 0 0 1-1v-9"/>',
      recipes: '<path d="M5 3h14v13a5 5 0 0 1-5 5h-4a5 5 0 0 1-5-5V3z"/><path d="M9 3v9M15 3v9"/>',
      foods: '<path d="M12 3c4 0 7 3 7 7 0 5-4 11-7 11S5 15 5 10c0-4 3-7 7-7z"/><path d="M12 3c1.5 2 1.5 4 0 6"/>',
      exercises: '<path d="M3 12h3M18 12h3M6 8v8M18 8v8M9 12h6"/>',
      users: '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>',
      organizations: '<path d="M3 21h18"/><path d="M5 21V7l7-4 7 4v14"/><path d="M9 21v-5h6v5M9 10h.01M15 10h.01"/>',
      checkins: '<rect x="5" y="4" width="14" height="17" rx="2"/><path d="M9 4a3 2 0 0 1 6 0M9 13l2 2 4-4"/>',
      ai_review: '<path d="M9 11l3 3L22 4"/><path d="M21 12v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11"/>',
      clients: '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0"/><path d="M16 4.5a3.5 3.5 0 0 1 0 7M18 14a6 6 0 0 1 3.5 6"/>',
      calendar: '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>',
      library: '<path d="M4 4h5v16H4zM10 4h5v16h-5z"/><path d="M16.5 5l3.5 1-3.6 14-3.4-.9"/>',
      blocks: '<rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/>',
      messages: '<path d="M21 12a8 8 0 0 1-11.6 7.1L4 20l1-4.6A8 8 0 1 1 21 12z"/>',
      ai: '<path d="M12 3l1.8 4.7L18.5 9.5l-4.7 1.8L12 16l-1.8-4.7L5.5 9.5l4.7-1.8z"/><path d="M19 15l.8 2.2L22 18l-2.2.8L19 21l-.8-2.2L16 18l2.2-.8z"/>',
      settings: '<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z"/>',
      bell: '<path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9"/><path d="M10.3 21a1.9 1.9 0 0 0 3.4 0"/>',
      search: '<circle cx="11" cy="11" r="7"/><path d="M20 20l-3.5-3.5"/>',
      sign_out: '<path d="M16 17l5-5-5-5M21 12H9M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/>',
      menu: '<path d="M4 7h16M4 12h16M4 17h16"/>',
      close: '<path d="M6 6l12 12M18 6L6 18"/>',
      switch: '<path d="M7 9l5-5 5 5M7 15l5 5 5-5"/>',
      open_panel: '<path d="M7 17L17 7M9 7h8v8"/>',
      manuals: '<path d="M12 6c-2-1.5-4.5-2-8-2v14c3.5 0 6 .5 8 2 2-1.5 4.5-2 8-2V4c-3.5 0-6 .5-8 2z"/><path d="M12 6v14"/>',
      image: '<rect x="3" y="4" width="18" height="16" rx="2.5"/><circle cx="9" cy="10" r="2"/><path d="M21 16l-5-5-9 9"/>'
    }.freeze

    # «Calendario» stays active on the client chooser and on every page of a
    # client's calendar (NUTRI-053).
    CALENDAR_CONTROLLER = /\A(client_)?calendar/
    # «Biblioteca» stays active on each of its tabs (exercises, recipes, templates).
    LIBRARY_CONTROLLERS = %w[library_exercises library_recipes library_templates item_images item_image_batches].freeze
    # Image styles (NUTRI-057): «Ajustes» in the coach panel, their own item for staff.
    IMAGE_STYLE_CONTROLLERS = %w[image_styles image_style_previews].freeze
    # Staff also reach the AI image drafts and the batch action from the same rail item (NUTRI-058).
    STAFF_IMAGE_CONTROLLERS = (IMAGE_STYLE_CONTROLLERS + %w[item_images item_image_batches]).freeze

    def backoffice_nav_items
      backoffice_area == :coach ? coach_nav_items : staff_nav_items
    end

    # The paths are the static markup of ICONS, never user input.
    def nav_icon(name, classes: "w-[19px] h-[19px] shrink-0")
      paths = ICONS.fetch(name).html_safe
      tag.svg(paths, viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", "stroke-width": "1.9",
                     class: classes, "aria-hidden": "true")
    end

    # Two letters for the avatar of a person or an organization.
    def nav_initials(name)
      name.to_s.split.first(2).map { |word| word[0] }.join.upcase.presence || "·"
    end

    private

    def staff_nav_items
      [
        nav_item(:home, backoffice_dashboard_path, t("backoffice.rail.home"), controller_name == "dashboard"),
        nav_item(:recipes, backoffice_recipes_path, t("backoffice.rail.recipes"), controller_name == "recipes"),
        nav_item(:foods, backoffice_foods_path, t("backoffice.rail.foods"), controller_name == "foods"),
        nav_item(:exercises, backoffice_exercises_path, t("backoffice.rail.exercises"), controller_name == "exercises"),
        nav_item(:users, backoffice_users_path, t("backoffice.rail.users"), controller_name == "users"),
        nav_item(:organizations, backoffice_organizations_path, t("backoffice.rail.organizations"),
                 controller_name == "organizations"),
        nav_item(:ai_review, backoffice_ai_review_path, t("backoffice.rail.ai_review"), controller_name == "ai_review",
                 badge: pending_ai_count),
        nav_item(:image, backoffice_image_styles_path, t("backoffice.rail.image_styles"),
                 STAFF_IMAGE_CONTROLLERS.include?(controller_name)),
        nav_item(:manuals, backoffice_manual_entries_path, t("backoffice.rail.manuals"),
                 controller_name == "manual_entries")
      ]
    end

    def coach_nav_items
      [
        nav_item(:home, backoffice_panel_root_path, t("backoffice.panel.nav.home"), controller_name == "dashboard"),
        nav_item(:clients, backoffice_panel_clients_path, t("backoffice.panel.nav.clients"), controller_name == "clients"),
        checkins_nav_item,
        notices_nav_item,
        nav_item(:calendar, backoffice_panel_calendar_path, t("backoffice.panel.nav.calendar"),
                 CALENDAR_CONTROLLER.match?(controller_name)),
        nav_item(:library, backoffice_panel_library_exercises_path, t("backoffice.panel.nav.library"),
                 LIBRARY_CONTROLLERS.include?(controller_name)),
        nav_item(:blocks, backoffice_panel_blocks_path, t("backoffice.panel.nav.blocks"), controller_name == "blocks"),
        messages_nav_item,
        nav_item(:ai, backoffice_panel_ai_generations_path, t("backoffice.panel.nav.ai"),
                 controller_name == "ai_generations"),
        nav_item(:settings, backoffice_panel_settings_path, t("backoffice.panel.nav.settings"),
                 controller_name == "settings" || IMAGE_STYLE_CONTROLLERS.include?(controller_name))
      ]
    end

    def checkins_nav_item
      pending = pending_checkin_reviews_count
      nav_item(:checkins, backoffice_panel_checkins_path, t("backoffice.panel.nav.checkins"),
               controller_name == "checkins", badge: pending,
                                              badge_label: (t("backoffice.panel.nav.checkins_pending", count: pending) if pending.positive?))
    end

    # Unread messages of the clients in reach as a badge (NUTRI-060).
    def messages_nav_item
      unread = unread_messages_count
      nav_item(:messages, backoffice_panel_messages_path, t("backoffice.panel.nav.messages"),
               %w[messages conversations].include?(controller_name), badge: unread,
               badge_label: (t("backoffice.panel.nav.messages_unread", count: unread) if unread.positive?))
    end

    def unread_messages_count
      @unread_messages_count ||= message_inbox_query.unread_total
    end

    # Shared with the inbox page, which reads its rows from the same query.
    def message_inbox_query
      @message_inbox_query ||= ConversationInboxQuery.new(conversations: policy_scope(Conversation),
                                                          organization: current_organization)
    end

    # The coach's unread notices as a badge (NUTRI-059).
    def notices_nav_item
      unread = unread_notices_count
      nav_item(:bell, backoffice_panel_notices_path, t("backoffice.panel.nav.notices"),
               %w[notices notification_preferences].include?(controller_name), badge: unread,
               badge_label: (t("backoffice.panel.nav.notices_unread", count: unread) if unread.positive?))
    end

    # Memoized like the check-ins count: the shell renders the nav twice. 0
    # for staff in support mode (no account of their own).
    def unread_notices_count
      @unread_notices_count ||= current_coach ? current_coach.notices.for_coach.unread.count : 0
    end

    # Pending reviews of the clients in reach (NUTRI-061). Memoized: the shell
    # renders the nav twice (rail and mobile menu).
    def pending_checkin_reviews_count
      @pending_checkin_reviews_count ||=
        CheckinInboxQuery.new(coach_links: policy_scope(current_organization.coach_clients)).pending_count
    end

    def nav_item(key, path, label, active, badge: 0, coming_soon: false, badge_label: nil)
      { key: key, path: path, label: label, active: active, badge: badge.to_i, coming_soon: coming_soon,
        badge_label: badge_label }
    end
  end
end
