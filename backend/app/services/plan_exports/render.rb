# frozen_string_literal: true

module PlanExports
  # Renders an export's PDF into Active Storage (NUTRI-039) → the export.
  #
  # Safe to run again: a finished or expired export is left alone, and one
  # that was `running` when its worker died starts over. Anything that can't
  # change by trying again (the link ended, the plan was emptied) fails the
  # export; any other error is raised for the caller to retry or report.
  class Render
    def self.call(export)
      new(export).call
    end

    def initialize(export)
      @export = export
    end

    def call
      return @export if @export.finished? || @export.expired?
      return @export.fail!("client_not_active") unless @export.coach_client.active?

      @export.update!(status: "running")
      store(PlanPdf::Renderer.call(PlanPdf::Document.call(client: @export.coach_client.client, request: @export.pdf_request)))
      @export
    rescue PlanPdf::Error => e
      @export.fail!(e.code)
    end

    private

    # The file is uploaded before the row says it is ready. If the export was
    # finished or deleted meanwhile (its client closed the account), the file
    # goes too.
    def store(bytes)
      blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(bytes), filename: @export.filename,
                                                    content_type: "application/pdf", identify: false)
      attached = @export.with_lock do
        next false if @export.finished?

        @export.update!(file: blob, status: "succeeded", finished_at: Time.current)
      end
    ensure
      blob&.purge_later unless attached
    end
  end
end
