# frozen_string_literal: true

require "rails_helper"

# Pickers of the coach panel block editors (NUTRI-051): server-rendered
# Turbo Frame results, each with the editor row to insert. Only what the
# organization can reach: its exercise library (published global + own) and
# its own blocks of the kinds the parent may contain.
RSpec.describe "Coach panel block pickers", type: :request do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }

  def page
    Nokogiri::HTML(response.body)
  end

  def result_names
    page.css("turbo-frame#block_picker_results [data-picker-result]").pluck("data-name")
  end

  describe "GET /admin/panel/blocks/picker/exercises" do
    let!(:squat) { create(:exercise, name: "Sentadilla") }
    let!(:own_draft) { create(:exercise, :private_item, :draft, organization: organization, name: "Sentadilla búlgara") }
    let!(:run) { create(:exercise, name: "Rodaje", type: "cardio", sport: "road") }

    before do
      create(:exercise, :draft, name: "Sentadilla global borrador")
      create(:exercise, :private_item, name: "Sentadilla ajena")
    end

    it "lists the published global catalog and the organization's own exercises, with the row template" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/picker/exercises", headers: { "Turbo-Frame" => "block_picker_results" }

      expect(response).to have_http_status(:ok)
      expect(result_names).to eq([ "Rodaje", "Sentadilla", "Sentadilla búlgara" ])
      result = page.at_css("[data-picker-result][data-name='Sentadilla']")
      expect(result.at_css("button[data-action='block-editor#add']")).to be_present
      template = Nokogiri::HTML(result.at_css("template[data-picker-template]").inner_html)
      expect(template.at_css("input[name='block[exercises][][exercise_id]']")["value"]).to eq(squat.id)
      expect(page.at_css("[data-picker-result][data-name='Sentadilla búlgara']").text)
        .to include(I18n.t("backoffice.panel.blocks.picker.own"), I18n.t("backoffice.panel.blocks.picker.draft"))
    end

    it "searches by name" do
      sign_in_coach(assistant)
      get "/admin/panel/blocks/picker/exercises", params: { q: "bulgara" }

      expect(result_names).to eq([ "Sentadilla búlgara" ])
    end

    it "keeps only the block's sport when asked, and shows its fields" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/picker/exercises", params: { sport: "road", only_sport: "1" }

      expect(result_names).to eq([ "Rodaje" ])
      template = Nokogiri::HTML(page.at_css("template[data-picker-template]").inner_html)
      expect(template.at_css("[data-field=duration]")["hidden"]).to be_nil
      expect(template.at_css("[data-field=weight_kg]")).to have_attribute("hidden")
    end

    it "ignores an unknown sport" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/picker/exercises", params: { sport: "curling", only_sport: "1" }

      expect(result_names.size).to eq(3)
    end

    it "says when nothing matches" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/picker/exercises", params: { q: "zzz" }

      expect(response.body).to include(CGI.escapeHTML(I18n.t("backoffice.panel.blocks.picker.no_results", query: "zzz")))
    end

    it "shows at most 30 results" do
      create_list(:exercise, 31, :private_item, organization: organization)
      sign_in_coach(coach)
      get "/admin/panel/blocks/picker/exercises"

      expect(result_names.size).to eq(30)
      expect(response.body).to include(I18n.t("backoffice.panel.blocks.picker.limit", count: 30))
    end
  end

  describe "GET /admin/panel/blocks/picker/blocks" do
    let!(:strength) { create(:block, organization: organization, name: "Fuerza A") }
    let!(:week) { create(:block, :week, organization: organization, name: "Semana base") }
    let!(:program) { create(:block, :program, organization: organization, name: "Programa corto") }
    let!(:parent_program) do
      create(:block, :program, organization: organization, name: "Macrociclo").tap do |parent|
        create(:block_slot, parent_block: parent, child_block: program, day_offset: 0)
      end
    end

    before do
      create(:block, name: "Fuerza ajena")
      create(:block, :meal, organization: organization, name: "Desayuno")
      create(:block_slot, parent_block: week, child_block: strength, day_offset: 0)
      create(:block_slot, parent_block: program, child_block: week, day_offset: 7)
    end

    it "offers a week the organization's sessions, with the slot template" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/picker/blocks", params: { parent_kind: "training_week" }

      expect(result_names).to eq([ "Fuerza A" ])
      template = Nokogiri::HTML(page.at_css("template[data-picker-template]").inner_html)
      expect(template.at_css("input[name='block[slots][][child_block_id]']")["value"]).to eq(strength.id)
      expect(template.at_css("input[name='block[slots][][day_offset]']")).to be_present
    end

    it "offers a program its weeks and programs with their length, without itself and the blocks containing it" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/picker/blocks", params: { parent_kind: "training_program", exclude_id: program.id }

      expect(result_names).to eq([ "Semana base" ])
      template = Nokogiri::HTML(page.at_css("template[data-picker-template]").inner_html)
      expect(template.at_css("li[data-row]")["data-length-days"]).to eq("7")

      get "/admin/panel/blocks/picker/blocks", params: { parent_kind: "training_program" }
      expect(result_names).to eq([ "Macrociclo", "Programa corto", "Semana base" ])
      lengths = page.css("[data-picker-result]").to_h do |result|
        [ result["data-name"], Nokogiri::HTML(result.at_css("template").inner_html).at_css("li")["data-length-days"] ]
      end
      expect(lengths).to eq("Macrociclo" => "14", "Programa corto" => "14", "Semana base" => "7")
    end

    it "searches by name and ignores an exclude_id of another organization" do
      sign_in_coach(assistant)
      get "/admin/panel/blocks/picker/blocks", params: { parent_kind: "training_week", q: "fuerza",
                                                         exclude_id: create(:block).id }

      expect(result_names).to eq([ "Fuerza A" ])
    end

    it "points to creating a session when there is none yet" do
      Block.where(organization: organization).find_each { |block| block.slots.destroy_all }
      Block.where(organization: organization, kind: "training_session").destroy_all
      sign_in_coach(coach)
      get "/admin/panel/blocks/picker/blocks", params: { parent_kind: "training_week" }

      expect(response.body).to include(I18n.t("backoffice.panel.blocks.picker.empty.training_week"))
      expect(page.at_css("a[href='/admin/panel/blocks/new?kind=training_session'][data-turbo-frame=_top]")).to be_present
    end
  end

  it "sends a visitor who isn't signed in to the sign-in page" do
    get "/admin/panel/blocks/picker/exercises"

    expect(response).to redirect_to("/admin/sign_in")
  end
end
