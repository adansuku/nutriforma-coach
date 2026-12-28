# frozen_string_literal: true

require "rails_helper"

# Public coach sign-up on the web (NUTRI-100).
RSpec.describe "Coach sign-up in the backoffice", type: :request do
  let(:valid) do
    { name: "Laura Gil", email: "laura@test.com", password: "password123", organization_name: "Club Norte", consent: "1" }
  end

  def sign_up(attributes = {})
    post "/admin/sign_up", params: { sign_up: valid.merge(attributes) }
  end

  def records
    [ User.count, Organization.count, Membership.count ]
  end

  it "shows the form to anonymous visitors, without the word token" do
    get "/admin/sign_up"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t("backoffice.auth.sign_up.title"), 'name="sign_up[organization_name]"')
    expect(Nokogiri::HTML(response.body).at("main").text).not_to match(/token/i)
  end

  it "creates the coach and organization and lands on the panel, without a JWT" do
    sign_up

    expect(response).to have_http_status(:see_other)
    expect(response).to redirect_to("/admin/panel")
    expect(response.headers["Authorization"]).to be_nil
    user = User.find_by!(email: "laura@test.com")
    expect(user).to have_attributes(role: "coach", name: "Laura Gil")
    expect(user.memberships.sole).to have_attributes(role: "owner")
    follow_redirect!
    expect(response.body).to include("Club Norte", I18n.t("backoffice.auth.sign_up.welcome"))
  end

  it "ignores a submitted role" do
    sign_up(role: "athlete")

    expect(User.sole.role).to eq("coach")
  end

  {
    { password: "123" } => "La contraseña es demasiado corta (6 caracteres mínimo)",
    { password: "a" * 129 } => "La contraseña es demasiado larga (128 caracteres máximo)",
    { name: "" } => "El nombre no puede estar en blanco",
    { organization_name: " " } => "El nombre de la organización no puede estar en blanco",
    { organization_name: "a" * 121 } => "El nombre de la organización es demasiado largo",
    { email: "nope" } => "El email no es válido",
    { email: "a\0@test.com" } => "El email no es válido",
    { name: "Laura\0" } => "El nombre no es válido",
    { password: "pass\0word123" } => "La contraseña no es válida"
  }.each do |attributes, message|
    it "re-renders with «#{message}» and creates nothing" do
      expect { sign_up(attributes) }.not_to(change { records })

      expect(response).to have_http_status(:unprocessable_content)
      expect(CGI.unescapeHTML(response.body)).to include(message)
      get "/admin/panel"
      expect(response).to redirect_to("/admin/sign_in")
    end
  end

  it "focuses the first invalid field and ties it to the error box" do
    sign_up(email: "nope", password: "123")

    page = Nokogiri::HTML(response.body)
    expect(page.at("input[autofocus]")["id"]).to eq("sign_up_email")
    expect(page.css("input[aria-invalid=true]").map { |input| input["id"] }).to eq(%w[sign_up_email sign_up_password])
    expect(page.at("#sign_up_password")["aria-describedby"]).to eq("password-hint form-errors")
  end

  describe "the consent" do
    it "asks for it with a link to the privacy policy in a new tab" do
      get "/admin/sign_up"

      page = Nokogiri::HTML(response.body)
      checkbox = page.at("input[type=checkbox][name='sign_up[consent]']")
      expect(checkbox["checked"]).to be_nil
      label = page.at("label[for='#{checkbox['id']}']")
      expect(label.text.squish).to eq("Acepto el tratamiento de mis datos según la política de privacidad.")
      expect(label.at("a").to_h).to include("href" => LegalHelper::DEFAULT_PRIVACY_POLICY_URL,
                                            "target" => "_blank", "rel" => "noopener")
    end

    it "saves when it was given" do
      sign_up

      expect(User.sole.consented_at).to be_within(5.seconds).of(Time.current)
    end

    [ "0", "", nil, "false", { "x" => "1" } ].each do |consent|
      it "creates nothing without it (#{consent.inspect}) and says so on the field" do
        expect { sign_up(consent: consent) }.not_to(change { records })

        expect(response).to have_http_status(:unprocessable_content)
        page = Nokogiri::HTML(response.body)
        expect(page.at("#form-errors").text.squish).to eq("Para continuar debes aceptar la política de privacidad.")
        expect(page.at("input[type=checkbox]").to_h)
          .to include("aria-invalid" => "true", "aria-describedby" => "form-errors", "autofocus" => "autofocus")
        expect(page.at("#sign_up_email")["value"]).to eq("laura@test.com")
      end
    end

    it "creates nothing when the field is missing" do
      expect { post "/admin/sign_up", params: { sign_up: valid.except(:consent) } }.not_to(change { records })

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "stays checked when the form is refused for another reason" do
      sign_up(email: "nope")

      checkbox = Nokogiri::HTML(response.body).at("input[type=checkbox]")
      expect(checkbox["checked"]).to eq("checked")
      expect(checkbox["aria-invalid"]).to be_nil
    end
  end

  it "keeps the API wording of the password error untouched" do
    post "/v1/auth/register", params: { user: { email: "api@test.com", password: "123", consent: true } }, as: :json

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body["error"]).to include("es demasiado corto")
  end

  it "ignores invitation tokens and client codes smuggled into the form" do
    invitation = create(:invitation, email: valid[:email], role: "assistant")
    link = create(:coach_client)

    sign_up(invitation_token: invitation.token, invitation_code: link.code)

    user = User.find_by!(email: valid[:email])
    expect(user.memberships.sole).to have_attributes(role: "owner")
    expect(invitation.reload.status).to eq("pending")
    expect(link.reload.client_id).to be_nil
  end

  it "answers 400 to a malformed form and creates nothing" do
    expect { post "/admin/sign_up", params: { sign_up: "x" } }.not_to(change { records })

    expect(response).to have_http_status(:bad_request)
  end

  it "starts a cookie session that does not authenticate the API" do
    sign_up

    get "/v1/users/me"

    expect(response).to have_http_status(:unauthorized)
  end

  it "does not let staff in support mode register a coach on their session" do
    admin = create(:admin)
    organization = create(:organization)
    sign_in admin, scope: :admin
    post "/admin/organizations/#{organization.id}/support"

    # The form redirects signed-in staff away, so their session is left as is.
    expect { sign_up }.not_to(change { records })
    expect(response).to redirect_to("/admin")
  end

  it "rejects a taken email" do
    create(:user, email: "laura@test.com")

    expect { sign_up }.not_to(change { records })

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("El email ya está en uso")
  end

  it "sends a signed-in coach to the panel without creating anything" do
    coach = create(:membership, :owner).user
    sign_in_coach(coach)

    get "/admin/sign_up"
    expect(response).to redirect_to("/admin/panel")
    expect { sign_up }.not_to(change { records })
    expect(response).to redirect_to("/admin/panel")
  end

  it "sends signed-in staff to the dashboard" do
    sign_in create(:admin), scope: :admin

    get "/admin/sign_up"

    expect(response).to redirect_to("/admin")
  end

  context "with forgery protection on" do
    around do |example|
      ActionController::Base.allow_forgery_protection = true
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    def form_token
      Nokogiri::HTML(response.body).at('input[name="authenticity_token"]')["value"]
    end

    it "rejects a post without the authenticity token" do
      expect { sign_up }.not_to(change { records })

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "renews the session on sign-in, so the previous CSRF token stops working" do
      get "/admin/sign_up"
      token = form_token

      post "/admin/sign_up", params: { sign_up: valid, authenticity_token: token }
      expect(response).to redirect_to("/admin/panel")

      expect(session[:_csrf_token]).to be_nil
      post "/admin/sign_out", params: { _method: "delete", authenticity_token: token }
      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
