# frozen_string_literal: true

require "rails_helper"

# NUTRI-114: «Aplicar bloque» on a client's calendar with a global template;
# the block screens of the panel stay the organization's own.
RSpec.describe "Coach panel block templates", type: :request do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization).user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:base) { "/admin/panel/clients/#{link.id}/calendar" }
  let(:template) { global_session(name: "Rondas de saco") }
  let(:retired) { global_session(status: "draft") }

  before { sign_in_coach(coach) }

  def apply(block, **options)
    post "#{base}/apply", params: { block_id: block.id, starts_on: "2027-01-04", range: "once", mode: "replace", **options }
    response
  end

  def client_sessions
    Session.joins(:training_plan).where(training_plans: { user_id: link.client_id })
  end

  it "previews and applies a published template" do
    expect(apply(template)).to have_http_status(:ok)
    expect(response.body).to include("Rondas de saco")
    expect(client_sessions).to be_empty

    expect(apply(template, confirm: 1)).to have_http_status(:see_other)
    expect(client_sessions.sole).to have_attributes(name: "Rondas de saco", source_block_id: template.id)
  end

  describe "the dialog" do
    def option_groups
      Nokogiri::HTML(response.body).css("select[name=block_id] optgroup").map do |group|
        [ group["label"], group.css("option").map(&:text) ]
      end
    end

    it "lists the templates after the own blocks, with the sport when the name does not say it" do
      create(:block, organization: organization, name: "Fuerza A")
      template.update!(sport: "boxing")
      global_session(name: "Técnica de PADEL", sport: "padel")
      global_session(name: "Cuestas", sport: "trail")
      global_composite("training_week", { 0 => template }, name: "Semana base")
      retired
      get "#{base}/apply/new"

      expect(option_groups).to eq([ [ "Sesión", [ "Fuerza A" ] ],
                                    [ "Plantillas de Nutriforma · Sesión", [ "Cuestas · Trail", "Rondas de saco · Boxeo", "Técnica de PADEL" ] ],
                                    [ "Plantillas de Nutriforma · Semana", [ "Semana base" ] ] ])
    end

    it "preselects the template of the link, also without own blocks" do
      get "#{base}/apply/new", params: { block_id: template.id }

      page = Nokogiri::HTML(response.body)
      expect(page.at_css("#calendar-apply-no-blocks")).to be_nil
      expect(page.at_css("select[name=block_id] option[selected]")["value"]).to eq(template.id)
    end

    it "shows the empty state only without own blocks and templates" do
      retired
      get "#{base}/apply/new"

      expect(Nokogiri::HTML(response.body).at_css("#calendar-apply-no-blocks")).to be_present
    end
  end

  it "is 404 for a retired template and another organization's block" do
    [ retired, create(:block, :published) ].each do |block|
      expect(apply(block, confirm: 1)).to have_http_status(:not_found)
    end
    expect(client_sessions).to be_empty
  end

  it "keeps the templates out of the own blocks list, the side panel, the pickers and the editor" do
    template

    [ "/admin/panel/blocks", "#{base}/blocks", "/admin/panel/blocks/picker/blocks?parent_kind=training_week" ].each do |page|
      get page
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("Rondas de saco")
    end
    get "/admin/panel/blocks/#{template.id}/edit"
    expect(response).to have_http_status(:not_found)
    delete "/admin/panel/blocks/#{template.id}"
    expect(response).to have_http_status(:not_found)
  end
end
