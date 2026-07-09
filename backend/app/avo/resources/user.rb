class Avo::Resources::User < Avo::BaseResource
  self.icon = "tabler/outline/users"
  self.search = {
    query: -> { query.ransack(email_cont: params[:q], m: "or").result(distinct: false) }
  }

  def fields
    field :id, as: :id
    field :email, as: :text
    field :name, as: :text
    field :subscription, as: :select, options: User::SUBSCRIPTIONS.index_by(&:itself)
    field :created_at, as: :date_time, only_on: :show
    field :profile, as: :has_one
  end
end
