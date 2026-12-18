# frozen_string_literal: true

module Admins
  # Page of the link that an organization member gets to set a new password
  # (NUTRI-103), GET/PUT /admin/reset_password. Public: the token is the proof.
  class MemberPasswordsController < WebController
    include Backoffice::CoachSignIn

    layout "backoffice_auth"
    before_action :keep_token_out_of_referer
    before_action :load_form

    def edit; end

    # No automatic sign-in. Whoever was signed in on this browser is signed
    # out, or the sign-in page would send them to that account's panel.
    def update
      return render :edit, status: :unprocessable_content unless @form.save

      close_web_session
      redirect_to new_admin_session_path, status: :see_other, notice: t("backoffice.auth.reset_password.updated")
    end

    private

    def load_form
      @form = MemberPasswordForm.new(form_params)
      render :unusable, status: :gone unless @form.usable_token?
    end

    # The emailed link brings `token`; the form, `reset_password[...]`.
    def form_params
      return params.permit(:token) if request.get? || request.head?

      lenient_params(:reset_password, :token, :password, :password_confirmation)
    end

    # The address holds the token: the page's own requests must not repeat it.
    # Not `no-referrer`, which sends a null Origin and fails the CSRF check.
    def keep_token_out_of_referer
      response.headers["Referrer-Policy"] = "strict-origin"
    end
  end
end
