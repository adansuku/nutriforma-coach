# frozen_string_literal: true

# Renders a long plan export (NUTRI-039) and tells whoever asked for it
# (`plan_export_ready`). Safe to run twice: PlanExports::Render leaves a
# finished export alone and the notice goes out once per export. Out of
# retries, the export is marked failed so the panel offers to try again.
class PlanExportJob < ApplicationJob
  include BoundedRetries

  queue_as :default

  def perform(export_id)
    export = PlanExports::Render.call(PlanExport.find(export_id))
    notify(export) if export.downloadable?
  end

  private

  def on_retries_exhausted(_error)
    PlanExport.find_by(id: arguments.first)&.fail!("render_failed")
  end

  # Nobody in support mode, nor someone who lost access to the client since.
  def notify(export)
    user = export.requested_by
    link = export.coach_client
    return unless user && link.active? && ClientCalendarPolicy.new(user, link).show?

    client = link.client
    Notify.call(user: user, kind: "plan_export_ready", dedupe_key: "plan_export_ready:#{export.id}",
                payload: { client_id: client.id, client_name: client.name.presence || client.email,
                           coach_client_id: link.id, plan_export_id: export.id })
  end
end
