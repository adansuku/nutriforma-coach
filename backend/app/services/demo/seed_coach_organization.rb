# frozen_string_literal: true

module Demo
  # `bin/rails demo:seed` (NUTRI-065): a multisport demo organization for the
  # coach panel (/admin/panel). Idempotent: it removes and rebuilds only its
  # own rows (see ClearCoachOrganization). Needs the base catalog and the week
  # templates of Accounts::CLIENTS (loaded here when missing; Demo::Error if a
  # template still is, with no demo row touched). Blocked in production, where
  # nothing demo may exist; staging is a production-mode deploy marked with
  # APP_ENV=staging.
  #
  # Accounts (password Demo::Accounts::PASSWORD): owner@, coach@, assistant@
  # and the clients of several sports (client.<key>@), all @demo.nutriforma.dev.
  # No email or push leaves the process: jobs go to a throwaway adapter.
  class SeedCoachOrganization
    Result = Data.define(:organization, :clients)

    def self.call
      new.call
    end

    def call
      Guard.call!
      ensure_catalog!
      I18n.with_locale(Accounts::LOCALE) do
        Clock.without_jobs { rebuild }
      end
    end

    private

    def ensure_catalog!
      SportCatalog.sync!
      return if Recipe.global.published.exists? && Exercise.global.published.exists? && missing_templates.empty?

      load_catalog
      raise Error, I18n.t("demo.errors.missing_template", locale: Accounts::LOCALE, keys: missing_templates.join(", ")) if missing_templates.any?
    end

    def load_catalog
      Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:seed")
      reenable(Rake::Task["catalog:seed"])
      Rake::Task["catalog:seed"].invoke
    end

    # { catalog_key => week template } of the clients' plans.
    def templates
      Block.global.published.where(kind: "training_week", catalog_key: template_keys).index_by(&:catalog_key)
    end

    def template_keys
      Accounts::CLIENTS.pluck(:template)
    end

    def missing_templates
      template_keys - templates.keys
    end

    # Rake runs each task once per process; the seed may run after others.
    def reenable(task)
      task.prerequisite_tasks.each { |prerequisite| reenable(prerequisite) }
      task.reenable
    end

    def rebuild
      clock = Clock.new
      timeline = Timeline.new(clock)
      ActiveRecord::Base.transaction do
        ClearCoachOrganization.new.call
        team = BuildTeam.new.call
        nutrition_week = BuildLibrary.new(organization: team.organization, author: team.coach).call
        clients = simulate_clients(timeline, team, nutrition_week)
        AddActivity.new(timeline: timeline, team: team, clients: clients).call
        Result.new(organization: team.organization, clients: clients.map(&:last))
      end
    ensure
      clock&.reset
    end

    def simulate_clients(timeline, team, nutrition_week)
      weeks = templates
      Accounts::CLIENTS.each_with_index.map do |definition, index|
        client = SimulateClient.new(timeline: timeline, team: team, definition: definition, index: index,
                                    blocks: [ weeks.fetch(definition[:template]), nutrition_week ]).call
        [ definition, client ]
      end
    end
  end
end
