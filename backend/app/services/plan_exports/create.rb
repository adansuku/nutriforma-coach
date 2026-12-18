# frozen_string_literal: true

module PlanExports
  # Exports a client's plan from the coach panel (NUTRI-039) → the PlanExport.
  #
  # `link` is the CoachClient, already scoped and authorized by the caller;
  # `requested_by` the User, nil for staff in support mode; `from`, `to` and
  # `include` raw request values. Raises PlanPdf::Error (a localised message)
  # before writing anything: invalid or too long range (92 days), unknown
  # `include`, nothing planned, or a link that is not active.
  #
  # Up to 7 days it renders at once and comes back succeeded (or failed, the
  # error reported). Longer, it comes back queued for PlanExportJob (failed if
  # the queue can't be reached), which tells `requested_by` when it is ready;
  # asking again for the same before it starts returns that one (once it
  # is running it may have read the plan before its last change).
  class Create
    def self.call(link:, requested_by:, from:, to:, include:)
      new(link: link, requested_by: requested_by,
          request: PlanPdf::Request.parse!(from: from, to: to, include: include, max_days: PlanExport::MAX_DAYS)).call
    end

    def initialize(link:, requested_by:, request:)
      @link = link
      @requested_by = requested_by
      @request = request
    end

    def call
      raise PlanPdf::Error, :client_not_active unless @link.active? && @link.client
      raise PlanPdf::Error, :nothing_planned unless PlanPdf::Items.new(client: @link.client, request: @request).any?

      @request.days <= PlanExport::INLINE_DAYS ? render_now : enqueue
    end

    private

    def render_now
      export = PlanExport.create!(status: "running", **attributes)
      Render.call(export)
    rescue StandardError => e
      raise if export.nil?

      give_up(export, e)
    end

    # The link's lock makes two clicks at once get the same export.
    def enqueue
      created = nil
      export = @link.with_lock do
        PlanExport.pending.where(status: "queued", **attributes).order(:created_at).last || (created = PlanExport.create!(attributes))
      end
      PlanExportJob.perform_later(created.id) if created
      export
    rescue StandardError => e
      raise if created.nil?

      give_up(created, e)
    end

    # Left unfinished, an export nobody will render would be handed back to
    # every new try until it goes stale.
    def give_up(export, error)
      Rails.logger.error("[PlanExports::Create] export=#{export.id} #{error.class}: #{error.message}")
      Sentry.capture_exception(error, extra: { plan_export_id: export.id })
      export.fail!("render_failed")
    end

    def attributes
      { coach_client: @link, requested_by: @requested_by, starts_on: @request.from, ends_on: @request.to,
        content: @request.include }
    end
  end
end
