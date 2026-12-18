# frozen_string_literal: true

require "rails_helper"

# Renaming the organization in «Ajustes» (NUTRI-103).
RSpec.describe "Coach panel organization rename", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let!(:owner) { create(:membership, :owner, organization: organization).user }
  let(:path) { "/admin/panel/settings" }

  def page
    Nokogiri::HTML(response.body)
  end

  def rename(name)
    patch path, params: { organization: { name: name } }
  end

  def menu
    page.css("nav").text
  end

  def form
    page.at_css("#organization_name")
  end

  context "when signed in as the owner" do
    before { sign_in_coach(owner) }

    it "renames it, and the menu and the screen show the new name" do
      get path
      expect(form["value"]).to eq("Club Norte")

      rename(" Club Sur ")

      expect(response).to redirect_to(path)
      expect(response).to have_http_status(:see_other)
      follow_redirect!
      expect(response.body).to include("La organización ahora se llama Club Sur.")
      expect(menu).to include("Club Sur")
      expect(response.body).not_to include("Club Norte")
    end

    {
      "a blank name" => [ " ", "Escribe el nombre de la organización." ],
      "a name that is too long" => [ "Z" * 121, "El nombre es demasiado largo (120 caracteres máximo)." ],
      "a null byte" => [ "ZZ\0Z", "El nombre tiene caracteres no válidos." ]
    }.each do |description, (name, message)|
      it "refuses #{description} by the field and keeps the saved name everywhere else" do
        rename(name)

        expect(response).to have_http_status(:unprocessable_content)
        expect(form["aria-invalid"]).to eq("true")
        expect(form["aria-describedby"].split).to include("organization_name_error")
        expect(form.key?("autofocus")).to be(true)
        expect(page.at_css("#organization_name_error").text).to eq(message)
        expect(form["value"].to_s).to eq(name.delete("\0").strip)
        expect(menu).to include("Club Norte")
        expect(page.css("header, section[aria-labelledby=settings-organization-title] p").text).to include("Club Norte")
        expect(page.text).not_to include("ZZ")
        expect(organization.reload.name).to eq("Club Norte")
      end
    end

    it "answers 400 to malformed parameters" do
      [ {}, { organization: "x" }, { organization: { name: [ "x" ] } }, { organization: { name: { a: "x" } } } ].each do |params|
        patch path, params: params
        expect(response).to have_http_status(:bad_request), params.inspect
      end
    end

    it "renames only the active organization, and nothing but its name" do
      other = create(:organization, name: "Ajena")

      patch path, params: { id: other.id, organization: { id: other.id, name: "Club Sur", ai_monthly_token_limit: 9 } }

      expect(other.reload.name).to eq("Ajena")
      expect(organization.reload).to have_attributes(name: "Club Sur", ai_monthly_token_limit: nil)
    end

    it "leaves no support event" do
      expect { rename("Club Sur") }.not_to change(SupportEvent, :count)
    end
  end

  %w[coach assistant].each do |role|
    it "shows #{role} no form and answers 403 when forced" do
      sign_in_coach(create(:membership, organization: organization, role: role).user)

      get path
      expect(form).to be_nil

      [ { organization: { name: "Club Sur" } }, {} ].each do |params|
        patch path, params: params
        expect(response).to have_http_status(:forbidden)
      end
      expect(organization.reload.name).to eq("Club Norte")
    end
  end

  it "follows the role in the active organization, for an owner who is only a coach in another one" do
    other = create(:organization, name: "Ajena")
    create(:membership, :owner, organization: other)
    create(:membership, organization: other, user: owner, role: "coach")
    sign_in_coach(owner)
    patch "/admin/panel/organization", params: { organization_id: other.id }

    get path
    expect(form).to be_nil
    rename("Club Sur")
    expect(response).to have_http_status(:forbidden)

    patch "/admin/panel/organization", params: { organization_id: organization.id }
    rename("Club Sur")
    expect(response).to redirect_to(path)
    expect([ organization, other ].map { |record| record.reload.name }).to eq([ "Club Sur", "Ajena" ])
  end

  it "sends anonymous visitors to the sign-in, with an app token (JWT) too" do
    [ {}, auth_header_for(owner), auth_header_for(create(:user)) ].each do |headers|
      patch path, params: { organization: { name: "Club Sur" } }, headers: headers

      expect(response).to redirect_to("/admin/sign_in")
    end
    expect(organization.reload.name).to eq("Club Norte")
  end

  context "with forgery protection on" do
    before do
      sign_in_coach(owner)
      ActionController::Base.allow_forgery_protection = true
    end

    after { ActionController::Base.allow_forgery_protection = false }

    it "needs the authenticity token of its form" do
      rename("Club Sur")
      expect(response).to have_http_status(:unprocessable_content)
      expect(organization.reload.name).to eq("Club Norte")

      get path
      token = form.ancestors("form").first.at_css("input[name=authenticity_token]")["value"]
      patch path, params: { authenticity_token: token, organization: { name: "Club Sur" } }
      expect(response).to redirect_to(path)
      expect(organization.reload.name).to eq("Club Sur")
    end
  end

  context "when signed in as staff" do
    let(:admin) { create(:admin) }

    before { sign_in admin, scope: :admin }

    it "can't without support mode" do
      rename("Club Sur")

      expect(response).to redirect_to("/admin")
      expect(organization.reload.name).to eq("Club Norte")
    end

    context "with support mode open" do
      before { post "/admin/organizations/#{organization.id}/support" }

      it "shows the form" do
        get path

        expect(form["value"]).to eq("Club Norte")
      end

      it "renames it, leaving the event" do
        expect { rename("Club Sur") }.to change(SupportEvent, :count).by(1)

        expect(SupportEvent.order(:created_at).last)
          .to have_attributes(admin: admin, organization_id: organization.id, action: "update",
                              resource_type: "Organization", resource_id: organization.id, detail: "settings#update")
      end

      # Turbo keeps a permanent element while its id stays the same.
      it "gives the support bar another id with the new name" do
        get path
        old_id = page.at_css(".support-bar")["id"]

        rename("Club Sur")
        follow_redirect!

        bar = page.at_css(".support-bar")
        expect(bar.text).to include("Club Sur")
        expect(bar["id"]).not_to eq(old_id)

        get "/admin/panel"
        expect(page.at_css(".support-bar")["id"]).to eq(bar["id"])
      end

      it "leaves no event when refused or when the name stays the same" do
        expect { rename(" ") }.not_to change(SupportEvent, :count)
        expect(page.at_css(".support-bar").text).to include("Club Norte")
        expect { rename("Z" * 121) }.not_to change(SupportEvent, :count)
        expect(page.at_css(".support-bar").text).to include("Club Norte")
        expect(page.text).not_to include("ZZ")
        expect { rename("Club Norte") }.not_to change(SupportEvent, :count)
        expect(response).to redirect_to(path)
      end
    end
  end
end
