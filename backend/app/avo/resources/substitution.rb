class Avo::Resources::Substitution < Avo::BaseResource
  # self.icon = "tabler/outline/users"
  # self.avatar = {
  #   source: :avatar
  # }
  # self.includes = []
  # self.attachments = []
  # self.search = {
  #   query: -> { query.ransack(id_eq: q, m: "or").result(distinct: false) }
  # }

  def fields
    field :id, as: :id
    # field :avatar, as: :avatar
    field :user, as: :belongs_to
    field :type, as: :text
    field :entity_id, as: :text
    field :original_id, as: :text
    field :new_id, as: :text
    field :reason, as: :text
    field :source, as: :text
  end
end
