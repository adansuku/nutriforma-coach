# frozen_string_literal: true

require "rails_helper"

# Public page of a member invitation (NUTRI-100): one context per visitor state.
RSpec.describe "Member invitation on the web", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:membership, :owner, organization: organization, user: create(:user, :coach, name: "Olga Ruiz")).user }
  let(:invitation) do
    create(:invitation, organization: organization, invited_by: owner, email: "nuevo@test.com", role: "assistant")
  end
  let(:path) { "/admin/invitations/#{invitation.token}" }

  def register(attributes = {})
    post "#{path}/register", params: { invitation: { name: "Nuria", password: "password123", consent: "1" }.merge(attributes) }
  end

  def login(password = "password123", **attributes)
    post "#{path}/sign_in", params: { invitation: { password: password }.merge(attributes) }
  end

  def checkbox
    Nokogiri::HTML(response.body).at("input[type=checkbox][name='invitation[consent]']")
  end

  def records
    [ User.count, Organization.count, Membership.count, invitation.reload.accepted_at ]
  end

  def text
    CGI.unescapeHTML(response.body)
  end

  def t(key, **options)
    I18n.t("backoffice.auth.invitation.#{key}", **options)
  end

  def expect_joined(user)
    expect(response).to have_http_status(:see_other)
    expect(response).to redirect_to("/admin/panel")
    expect(response.headers["Authorization"]).to be_nil
    expect(organization.memberships.find_by!(user: user).role).to eq("assistant")
    expect(invitation.reload.accepted_by).to eq(user)
    expect(user.reload.role).to eq("coach")
    expect(session[:panel_organization_id]).to eq(organization.id)
    follow_redirect!
    expect(text).to include("Club Norte", t("joined", organization: "Club Norte"))
  end

  before { invitation }

  context "without an account for the invited email" do
    it "shows who invites, the organization, the role and the registration form" do
      get path

      expect(response).to have_http_status(:ok)
      expect(text).to include("Club Norte", "nuevo@test.com",
                              t("invited_by", inviter: "Olga Ruiz", role: "asistente"))
      expect(response.body).to include('name="invitation[name]"', 'name="invitation[password]"')
      expect(response.body).not_to include('name="invitation[email]"')
      expect(Nokogiri::HTML(response.body).at("main").text).not_to match(/token/i)
    end

    it "omits the inviter when staff invited" do
      invitation.update!(invited_by: nil)

      get path

      expect(text).to include(t("invited", role: "asistente"))
      expect(text).not_to include("Olga Ruiz")
    end

    it "creates the account, joins and opens the panel, with no organization of their own" do
      expect { register }.not_to change(Organization, :count)

      expect_joined(User.find_by!(email: "nuevo@test.com"))
    end

    it "takes the email from the invitation and never a role" do
      register(email: "other@test.com", role: "owner")

      expect(User.exists?(email: "other@test.com")).to be(false)
      expect(organization.memberships.find_by!(user: User.find_by!(email: "nuevo@test.com")).role).to eq("assistant")
    end

    {
      { password: "123" } => "La contraseña es demasiado corta (6 caracteres mínimo)",
      { name: "" } => "El nombre no puede estar en blanco"
    }.each do |attributes, message|
      it "re-renders with «#{message}» and creates nothing" do
        expect { register(attributes) }.not_to(change { records })

        expect(response).to have_http_status(:unprocessable_content)
        expect(text).to include(message)
      end
    end

    it "requires the consent and saves it with the account" do
      expect { register(consent: "0") }.not_to(change { records })
      expect(response).to have_http_status(:unprocessable_content)
      expect(text).to include("Para continuar debes aceptar la política de privacidad.")
      expect(checkbox["aria-invalid"]).to eq("true")

      register

      expect(User.find_by!(email: "nuevo@test.com").consented_at).to be_within(5.seconds).of(Time.current)
    end

    it "keeps the box checked when the form is refused for another reason" do
      register(password: "123")

      expect(checkbox["checked"]).to eq("checked")
    end

    it "rejects a sign-in attempt" do
      expect { login }.not_to(change { records })

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  context "with an account for the invited email" do
    let!(:user) { create(:user, email: "nuevo@test.com", consented_at: 1.month.ago) }

    it "asks only for the password" do
      get path

      expect(response).to have_http_status(:ok)
      expect(text).to include(t("sign_in_hint"))
      expect(response.body).not_to include('name="invitation[name]"')
      expect(checkbox).to be_nil
    end

    it "signs in, accepts and opens the panel" do
      login

      expect_joined(user)
    end

    it "keeps the joined organization active for someone with an older one" do
      create(:membership, :owner, user: user, organization: create(:organization, name: "Otro"), created_at: 1.year.ago)

      login

      expect_joined(user)
    end

    it "rejects a wrong password without signing in" do
      expect { login("wrong-password") }.not_to(change { records })

      expect(response).to have_http_status(:unprocessable_content)
      expect(text).to include(t("wrong_password"))
      get "/admin/panel"
      expect(response).to redirect_to("/admin/sign_in")
    end

    it "answers 422, not an error page, to a password with a null byte" do
      expect { login("password123\u0000") }.not_to(change { records })

      expect(response).to have_http_status(:unprocessable_content)
      expect(text).to include(t("wrong_password"))
    end

    it "rejects registering again with the taken email" do
      expect { register }.not_to(change { records })

      expect(response).to have_http_status(:unprocessable_content)
      expect(text).to include("El email ya está en uso")
    end

    it "signs a staff admin out, recording the support exit" do
      admin = create(:admin)
      sign_in admin, scope: :admin
      post "/admin/organizations/#{organization.id}/support"

      expect { login }.to change { SupportEvent.where(action: "exit", admin: admin).count }.by(1)

      expect_joined(user)
      get "/admin"
      expect(response).to redirect_to("/admin/panel")
    end
  end

  context "when signed in with the invited email" do
    let(:consented_at) { Time.zone.local(2026, 1, 2) }
    let(:user) do
      create(:membership, user: create(:user, :coach, email: "nuevo@test.com", consented_at: consented_at)).user
    end

    before { sign_in_coach(user) }

    it "offers to accept and joins" do
      get path
      expect(response).to have_http_status(:ok)
      expect(text).to include(t("accept"))

      expect(checkbox).to be_nil

      post "#{path}/accept"

      expect_joined(user)
      expect(user.reload.consented_at).to eq(consented_at)
    end

    it "does not overwrite the consent the account already gave" do
      post "#{path}/accept", params: { invitation: { consent: "1" } }

      expect_joined(user)
      expect(user.reload.consented_at).to eq(consented_at)
    end

    context "without a recorded consent" do
      let(:consented_at) { nil }

      it "requires it to accept and saves it" do
        get path
        expect(checkbox).to be_present

        [ {}, { invitation: "x" }, { invitation: [ "1" ] }, { invitation: { consent: "0" } }, { invitation: { consent: { x: "1" } } } ].each do |params|
          expect { post "#{path}/accept", params: params }.not_to(change { records })

          expect(response).to have_http_status(:unprocessable_content)
          expect(text).to include("Para continuar debes aceptar la política de privacidad.")
          expect(checkbox["aria-invalid"]).to eq("true")
        end
        expect(user.reload.consented_at).to be_nil

        post "#{path}/accept", params: { invitation: { consent: "1" } }

        expect_joined(user)
        expect(user.reload.consented_at).to be_within(5.seconds).of(Time.current)
      end
    end
  end

  context "with an account that never gave its consent" do
    let!(:user) { create(:user, email: "nuevo@test.com", consented_at: nil) }

    it "requires it to sign in and accept, without signing in, and saves it" do
      get path
      expect(checkbox).to be_present

      expect { login }.not_to(change { records })
      expect(response).to have_http_status(:unprocessable_content)
      expect(text).to include("Para continuar debes aceptar la política de privacidad.")
      get "/admin/panel"
      expect(response).to redirect_to("/admin/sign_in")

      login(consent: "1")

      expect_joined(user)
      expect(user.reload.consented_at).to be_within(5.seconds).of(Time.current)
    end

    it "saves nothing with a wrong password, and keeps the box checked" do
      login("wrong-password", consent: "1")

      expect(response).to have_http_status(:unprocessable_content)
      expect(checkbox["checked"]).to eq("checked")
      expect(user.reload.consented_at).to be_nil
    end

    it "saves nothing on the existing account when someone posts the registration form" do
      before = user.reload.attributes

      expect { register }.not_to(change { records })

      expect(response).to have_http_status(:unprocessable_content)
      expect(user.reload.attributes).to eq(before)
    end
  end

  describe "the athlete warning" do
    let(:warning) { I18n.t("backoffice.auth.invitation.athlete_warning") }

    it "warns an athlete account before accepting" do
      create(:user, email: "nuevo@test.com")

      get path

      expect(response.body).to include(warning)
    end

    it "does not warn a coach account" do
      create(:user, :coach, email: "nuevo@test.com")

      get path

      expect(response.body).not_to include(warning)
    end

    it "does not warn when there is no account yet" do
      get path

      expect(response.body).not_to include(warning)
    end
  end

  context "when signed in with another email" do
    let(:other) { create(:membership).user }

    before { sign_in_coach(other) }

    it "explains it and accepts nothing" do
      get path
      expect(response).to have_http_status(:ok)
      expect(text).to include(t("another_email", current: other.email), t("switch_account"))
      expect(response.body).not_to include("#{path}/accept")

      expect do
        post "#{path}/accept"
        register
        login
      end.not_to(change { records })
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "signs out and comes back to the link" do
      delete "#{path}/session"

      expect(response).to redirect_to(path)
      follow_redirect!
      expect(text).to include(t("register_hint"))
      get "/admin/panel"
      expect(response).to redirect_to("/admin/sign_in")
    end
  end

  context "when already a member of the organization" do
    let!(:user) { create(:membership, organization: organization, user: create(:user, :coach, email: "nuevo@test.com")).user }

    it "says so with a link to the panel, signed in or not" do
      get path
      expect(response).to have_http_status(:ok)
      expect(text).to include(t("already_member"), 'href="/admin/panel"')

      sign_in_coach(user)
      get path
      expect(text).to include(t("already_member"))
      expect { post "#{path}/accept" }.not_to(change { records })
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  context "when the invited email is an active client" do
    before do
      client = create(:user, email: "nuevo@test.com")
      create(:coach_client, :active, organization: organization, coach: owner, client: client)
    end

    it "explains it and creates nothing" do
      get path
      expect(response).to have_http_status(:ok)
      expect(text).to include(t("active_client"))
      expect(response.body).not_to include("<form")

      expect { login }.not_to(change { records })
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  %i[expired revoked accepted].each do |state|
    context "when the invitation is #{state}" do
      let(:invitation) { create(:invitation, state, organization: organization, email: "nuevo@test.com") }

      it "answers 410 with its message and no form, and creates nothing" do
        get path
        expect(response).to have_http_status(:gone)
        expect(text).to include(t("#{state}.title"), t("#{state}.body"))
        expect(response.body).not_to include("<form")

        expect do
          register
          login
          post "#{path}/accept"
        end.not_to(change { records })
        expect(response).to have_http_status(:gone)
      end
    end
  end

  it "writes the role in lower case inside the sentence" do
    get path

    expect(text).to include("como asistente.")
    expect(text).not_to include("como Asistente")
  end

  it "keeps the token of the address over any token or id sent in the form" do
    other = create(:invitation, email: "nuevo@test.com", role: "coach")

    post "#{path}/register", params: {
      token: other.token, invitation_token: other.token,
      invitation: { name: "Nuria", password: "password123", consent: "1", token: other.token,
                    invitation_token: other.token, organization_id: other.organization_id }
    }

    expect(User.find_by!(email: "nuevo@test.com").memberships.sole.organization).to eq(organization)
    expect(other.reload.status).to eq("pending")
  end

  it "answers 400 to a malformed form and creates nothing" do
    expect do
      post "#{path}/register", params: { invitation: "x" }
    end.not_to(change { records })

    expect(response).to have_http_status(:bad_request)
  end

  it "starts a cookie session that does not authenticate the API" do
    register

    get "/v1/users/me"
    expect(response).to have_http_status(:unauthorized)
    get "/v1/organizations"
    expect(response).to have_http_status(:unauthorized)
  end

  it "points a member opening their used link to the panel, not to the sign-in" do
    register
    expect(response).to redirect_to("/admin/panel")

    get path

    expect(response).to have_http_status(:gone)
    expect(Nokogiri::HTML(response.body).at("main a")["href"]).to eq("/admin/panel")
  end

  it "points anyone else opening a used link to the sign-in" do
    invitation.update!(accepted_at: Time.current, accepted_by: create(:user))

    get path

    expect(Nokogiri::HTML(response.body).at("main a")["href"]).to eq("/admin/sign_in")
  end

  it "explains it to a signed-in coach who is an active client of the organization" do
    user = create(:membership, user: create(:user, :coach, email: "nuevo@test.com")).user
    create(:coach_client, :active, organization: organization, coach: owner, client: user)
    sign_in_coach(user)

    get path
    expect(text).to include(t("active_client"))
    expect(response.body).not_to include("#{path}/accept")
    expect { post "#{path}/accept" }.not_to(change { records })
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "does not accept for an anonymous visitor" do
    create(:user, email: "nuevo@test.com")

    expect { post "#{path}/accept" }.not_to(change { records })

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "answers 404 with a clear message for an unknown link" do
    get "/admin/invitations/nope"

    expect(response).to have_http_status(:not_found)
    expect(text).to include(t("unknown.title"))
    expect(response.body).not_to include("<form")

    post "/admin/invitations/nope/register", params: { invitation: { name: "X", password: "password123" } }
    expect(response).to have_http_status(:not_found)
  end

  context "with forgery protection on" do
    around do |example|
      ActionController::Base.allow_forgery_protection = true
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    def form_token(action)
      Nokogiri::HTML(response.body).at("form[action='#{action}'] input[name=authenticity_token]")["value"]
    end

    %w[register sign_in accept].each do |action|
      it "rejects a post to #{action} without the authenticity token" do
        create(:user, email: "nuevo@test.com") unless action == "register"

        expect do
          post "#{path}/#{action}", params: { invitation: { name: "Nuria", password: "password123" } }
        end.not_to(change { records })

        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    it "accepts the registration form as the page sends it" do
      get path

      post "#{path}/register", params: { authenticity_token: form_token("#{path}/register"),
                                         invitation: { name: "Nuria", password: "password123", consent: "1" } }

      expect_joined(User.find_by!(email: "nuevo@test.com"))
    end

    { "without the box when the consent is recorded" => [ 1.month.ago, {} ],
      "with the box when it is not" => [ nil, { invitation: { consent: "1" } } ] }.each do |description, (consented_at, fields)|
      it "accepts «Aceptar» as the page sends it, #{description}" do
        user = create(:membership, user: create(:user, :coach, email: "nuevo@test.com", consented_at: consented_at)).user
        get "/admin/sign_in"
        post "/admin/sign_in", params: { authenticity_token: form_token("/admin/sign_in"),
                                         admin: { email: user.email, password: "password123" } }
        get path
        expect(checkbox.present?).to be(consented_at.nil?)

        post "#{path}/accept", params: { authenticity_token: form_token("#{path}/accept"), **fields }

        expect_joined(user)
      end
    end

    it "rejects signing out to switch account without the authenticity token" do
      expect { delete "#{path}/session" }.not_to raise_error

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "renews the session on sign-in through the invitation, so the old CSRF token is gone" do
      create(:user, email: "nuevo@test.com", consented_at: 1.month.ago)
      get path
      token = form_token("#{path}/sign_in")

      post "#{path}/sign_in", params: { invitation: { password: "password123" }, authenticity_token: token }
      expect(response).to redirect_to("/admin/panel")

      expect(session[:_csrf_token]).to be_nil
      post "/admin/sign_out", params: { _method: "delete", authenticity_token: token }
      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
