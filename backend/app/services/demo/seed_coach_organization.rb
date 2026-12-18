# frozen_string_literal: true

module Demo
  # `bin/rails demo:seed` (NUTRI-065): a multisport demo organization for the
  # coach panel (/admin/panel). Idempotent: it removes and rebuilds only its
  # own rows (see ClearCoachOrganization). Needs the base catalog (loaded here
  # when empty). Blocked in production, where nothing demo may exist; staging
  # is a production-mode deploy marked with APP_ENV=staging.
  #
  # Accounts (password Demo::Accounts::PASSWORD): owner@, coach@, assistant@
  # and one client per sport (client.<key>@), all @demo.nutriforma.dev.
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
      return if Recipe.global.published.exists? && Exercise.global.published.exists?

      Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:seed")
      reenable(Rake::Task["catalog:seed"])
      Rake::Task["catalog:seed"].invoke
    end

    # Rake runs each task once per process; the seed may run after others.
    def reenable(task)
      task.prerequisite_tasks.each { |prerequisite| reenable(prerequisite) }
      task.reenable
    end

    def rebuild
      clock = Clock.new
      timeline = Timeline.new(clock)
      ClearCoachOrganization.new.call
      ActiveRecord::Base.transaction do
        team = BuildTeam.new.call
        library = BuildLibrary.new(organization: team.organization, author: team.coach).call
        clients = simulate_clients(timeline, team, library)
        AddActivity.new(timeline: timeline, team: team, clients: clients).call
        Result.new(organization: team.organization, clients: clients.map(&:last))
      end
    ensure
      clock&.reset
    end

    def simulate_clients(timeline, team, library)
      Accounts::CLIENTS.each_with_index.map do |definition, index|
        client = SimulateClient.new(timeline: timeline, team: team, library: library, definition: definition,
                                    index: index).call
        [ definition, client ]
      end
    end
  end
end
