class Avo::Resources::Exercise < Avo::BaseResource
  self.icon = "tabler/outline/barbell"
  self.search = {
    query: -> { query.ransack(name_cont: params[:q], m: "or").result(distinct: false) }
  }

  def fields
    field :id, as: :id
    field :name, as: :text
    field :type, as: :select, options: Exercise::TYPES.index_by(&:itself)
    field :muscle_group, as: :text
    field :equipment, as: :select, options: { "home" => "home", "gym" => "gym" }
    field :sport, as: :select, options: Exercise::SPORTS.index_by(&:itself)
    field :level, as: :select, options: Exercise::LEVELS.index_by(&:itself)
    field :video_url, as: :text
    field :image_url, as: :text
    field :status, as: :select, options: Catalogable::STATUSES.index_by(&:itself)
    field :ai_origin, as: :code, language: "json", only_on: %i[show edit]
  end
end
