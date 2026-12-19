# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Backoffice internal manual", type: :request do
  let(:operator) { create(:admin, role: "operator") }
  let(:superadmin) { create(:admin, role: "superadmin") }
  let(:valid) { { title: "Motor", category: "training", position: 1, body: "## Hola" } }
  let!(:entry) { create(:manual_entry, key: "seeded", title: "Check-in semanal", category: "tracking") }

  def page
    Nokogiri::HTML5(response.body)
  end

  context "when signed in as an operator" do
    before { sign_in operator, scope: :admin }

    it "lists entries grouped by category in the fixed order, with the nav item" do
      create(:manual_entry, title: "Catálogo de recetas", category: "catalog")
      create(:manual_entry, title: "Planes", category: "training")

      get "/admin/manual"

      expect(response).to have_http_status(:ok)
      expect(page.css("main section h2").map { |h| h.text.strip })
        .to eq([ "Entrenamiento", "Seguimiento", "Catálogos" ])
      expect(page.css("main section a").map { |a| a.text.strip })
        .to eq([ "Planes", "Check-in semanal", "Catálogo de recetas" ])
      expect(page.css("nav a[href='/admin/manual']").map { |a| a.text.strip }).to all(include("Manuales"))
      expect(page.css("nav a[href='/admin/manual']").size).to eq(2)
    end

    it "shows an empty state" do
      entry.destroy!

      get "/admin/manual"

      expect(response.body).to include(I18n.t("backoffice.manual.empty"))
    end

    it "renders the Markdown sanitized and offers no delete" do
      entry.update!(body: "## Pasos\n\n<script>alert(1)</script>\n\n[x](javascript:alert(2))\n\n<b onclick=\"a()\">b</b>")

      get "/admin/manual/#{entry.id}"

      article = page.at("main article")
      expect(article.at("h3").text).to eq("Pasos")
      expect(article.to_html).not_to include("<script", "javascript:", "onclick")
      expect(page.css("main input[value='delete']")).to be_empty
    end

    it "creates an entry from the form" do
      get "/admin/manual/new"
      expect(response).to have_http_status(:ok)

      post "/admin/manual", params: { manual_entry: valid.merge(key: "forged") }

      created = ManualEntry.find_by!(title: "Motor")
      expect(created).to have_attributes(key: nil, category: "training", position: 1, body: "## Hola")
      expect(response).to redirect_to("/admin/manual/#{created.id}")
    end

    it "edits an entry through the form override, leaving the key alone" do
      get "/admin/manual/#{entry.id}/edit"
      expect(response).to have_http_status(:ok)
      expect(page.at("main form")["action"]).to eq("/admin/manual/#{entry.id}")

      post "/admin/manual/#{entry.id}", params: { _method: "patch", manual_entry: { title: "Nuevo", key: "other" } }

      expect(response).to redirect_to("/admin/manual/#{entry.id}")
      expect(entry.reload).to have_attributes(title: "Nuevo", key: "seeded")
    end

    it "answers 422 with the errors for blank or unknown values" do
      post "/admin/manual", params: { manual_entry: valid.merge(title: "", body: "", category: "nope") }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at("[role=alert]").text).to include("Título", "Contenido", "Categoría")

      patch "/admin/manual/#{entry.id}", params: { manual_entry: { title: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at("main h1").text.strip).to eq("Check-in semanal")
      expect(entry.reload.title).to eq("Check-in semanal")
    end

    it "cannot delete" do
      delete "/admin/manual/#{entry.id}"

      expect(response).to redirect_to("/admin")
      expect(flash[:alert]).to eq(I18n.t("errors.not_authorized"))
      expect(ManualEntry.exists?(entry.id)).to be(true)
    end

    it "answers the backoffice 404 for an unknown id" do
      [ SecureRandom.uuid, "nope" ].each do |id|
        get "/admin/manual/#{id}"

        expect(response).to have_http_status(:not_found)
        expect(response.media_type).to eq("text/html")
      end
    end
  end

  context "when signed in as a superadmin" do
    before { sign_in superadmin, scope: :admin }

    it "deletes through the confirmation form" do
      get "/admin/manual/#{entry.id}"
      expect(page.at("main form[data-turbo-confirm]")).to be_present

      post "/admin/manual/#{entry.id}", params: { _method: "delete" }

      expect(response).to redirect_to("/admin/manual")
      expect(ManualEntry.exists?(entry.id)).to be(false)
    end
  end

  context "when signed in as a coach" do
    before { sign_in_coach(create(:membership, role: "owner").user) }

    it "redirects to the coach panel without touching anything" do
      get "/admin/manual"
      expect(response).to redirect_to("/admin/panel")

      get "/admin/manual/#{entry.id}"
      expect(response).to redirect_to("/admin/panel")

      delete "/admin/manual/#{entry.id}"
      expect(response).to redirect_to("/admin/panel")
      expect(ManualEntry.exists?(entry.id)).to be(true)
    end
  end

  context "when signed out" do
    it "sends to the login" do
      get "/admin/manual"
      expect(response).to redirect_to("/admin/sign_in")

      post "/admin/manual", params: { manual_entry: valid }
      expect(response).to redirect_to("/admin/sign_in")
      expect(ManualEntry.count).to eq(1)
    end
  end

  # One example per action and role: the whole permission matrix of the manual.
  describe "permission matrix" do
    actions = {
      index: -> { get "/admin/manual" },
      show: -> { get "/admin/manual/#{entry.id}" },
      new: -> { get "/admin/manual/new" },
      edit: -> { get "/admin/manual/#{entry.id}/edit" },
      create: -> { post "/admin/manual", params: { manual_entry: valid } },
      update: -> { patch "/admin/manual/#{entry.id}", params: { manual_entry: { title: "Changed" } } },
      destroy: -> { delete "/admin/manual/#{entry.id}" }
    }

    def snapshot
      ManualEntry.order(:id).pluck(:id, :title, :body, :category, :position, :key)
    end

    shared_examples "no access" do |redirect|
      actions.each do |action, call|
        it "cannot #{action}" do
          expect { instance_exec(&call) }.not_to(change { snapshot })

          expect(response).to redirect_to(redirect)
          expect(response.body).not_to include(entry.title)
        end
      end
    end

    %w[operator superadmin].each do |role|
      context "with a #{role}" do
        before { sign_in create(:admin, role: role), scope: :admin }

        %i[index show new edit].each do |action|
          it "can #{action}" do
            instance_exec(&actions[action])

            expect(response).to have_http_status(:ok)
          end
        end

        it "can create" do
          expect { instance_exec(&actions[:create]) }.to change(ManualEntry, :count).by(1)
        end

        it "can update" do
          expect { instance_exec(&actions[:update]) }.to change { entry.reload.title }.to("Changed")
        end

        it "#{role == 'superadmin' ? 'can' : 'cannot'} destroy and #{role == 'superadmin' ? 'sees' : 'does not see'} the button" do
          get "/admin/manual/#{entry.id}"
          expect(page.css("main input[name='_method'][value='delete']").size).to eq(role == "superadmin" ? 1 : 0)

          expect { instance_exec(&actions[:destroy]) }.to change(ManualEntry, :count).by(role == "superadmin" ? -1 : 0)
        end
      end
    end

    %w[owner coach assistant].each do |role|
      context "with a coach-side member (#{role})" do
        before { sign_in_coach(create(:membership, role: role).user) }

        include_examples "no access", "/admin/panel"

        it "has no manual item in the panel menu" do
          get "/admin/panel"

          expect(response).to have_http_status(:ok)
          expect(page.css("a[href^='/admin/manual']")).to be_empty
        end
      end
    end

    context "with an athlete without membership" do
      before { sign_in create(:user), scope: :user }

      include_examples "no access", "/admin/sign_in"
    end

    context "with an anonymous visitor" do
      include_examples "no access", "/admin/sign_in"
    end
  end

  describe "malformed input from staff" do
    before { sign_in operator, scope: :admin }

    it "answers 400, not 500, when the entry payload is missing or not a hash" do
      [ {}, { manual_entry: "text" } ].each do |params|
        post "/admin/manual", params: params
        expect(response).to have_http_status(:bad_request), "create #{params}"

        patch "/admin/manual/#{entry.id}", params: params
        expect(response).to have_http_status(:bad_request), "update #{params}"
      end
    end

    it "answers 422 for a position that is not an integer in range" do
      [ "", "abc", "1.5", "-1", "10000", "99999999999999999999" ].each do |position|
        post "/admin/manual", params: { manual_entry: valid.merge(position: position) }

        expect(response).to have_http_status(:unprocessable_content), position.inspect
      end
      expect(ManualEntry.count).to eq(1)
    end

    it "escapes markup in the title everywhere it is shown" do
      entry.update!(title: %("><script>alert(1)</script>))

      [ "/admin/manual", "/admin/manual/#{entry.id}", "/admin/manual/#{entry.id}/edit" ].each do |path|
        get path

        expect(response.body).not_to include("<script>alert(1)"), path
      end
    end
  end
end
