# frozen_string_literal: true

module Demo
  # The organization and its three members (owner, coach, assistant), joined
  # the way real ones do: CreateOrganization for the owner and the invitation
  # flow for the others.
  class BuildTeam
    Team = Data.define(:organization, :owner, :coach, :assistant) do
      def member(role)
        public_send(role)
      end
    end

    def call
      owner = create_user(:owner)
      organization = CreateOrganization.new(owner: owner, name: Accounts.organization_name).call
      coach = join(organization, owner, :coach, "coach")
      assistant = join(organization, owner, :assistant, "assistant")
      Team.new(organization: organization, owner: owner, coach: coach, assistant: assistant)
    end

    private

    def create_user(role)
      User.create!(email: Accounts.team_email(role), password: Accounts::PASSWORD, role: "coach", consented_at: Time.current,
                   name: I18n.t("demo.team.#{role}", locale: Accounts::LOCALE))
    end

    def join(organization, owner, role, organization_role)
      user = create_user(role)
      invitation = InviteMember.new(organization: organization, invited_by: owner, email: user.email,
                                    role: organization_role).call
      AcceptInvitation.new(user: user, invitation: invitation).call
      user
    end
  end
end
