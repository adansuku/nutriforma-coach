# frozen_string_literal: true

module Calendar
  # Moves one session or meal of a client to another date (NUTRI-048),
  # possibly into another plan window (found or created like any operation,
  # Calendar::PlanWindows). Without `position` it goes after the date's
  # items; with one it is inserted there and the date's items are renumbered.
  # On the same date only a new `position` makes sense (a reorder).
  #
  # The operation (kind "move") records in `payload.moved` every row whose
  # plan, day or position changed, and the plans it created, so undo puts
  # everything back (Calendar::Revert).
  #
  # → Calendar::Result: operation and report { moved: { type:, id:,
  #   from_date:, to_date:, position: }, counts: { plans_created: } }.
  # Errors: ActiveRecord::RecordNotFound (link of another organization, item
  # of another user); Calendar::Error client_not_active, invalid_item_type,
  # invalid_dates, invalid_position, completed_item, same_date.
  class MoveItem
    include ClientLock

    KINDS = {
      "session" => { model: Session, plan: :training_plan, plan_type: :training, plan_key: "training_plan_id" },
      "meal" => { model: Meal, plan: :nutrition_plan, plan_type: :nutrition, plan_key: "nutrition_plan_id" }
    }.freeze

    def self.find_item(client, type, id)
      kind = KINDS[type.to_s] or raise Error, :invalid_item_type

      kind[:model].joins(kind[:plan]).where(kind[:plan].to_s.pluralize => { user_id: client.id }).find(id)
    end

    def initialize(organization:, coach_client:, performed_by:, type:, id:, to_date:, position: nil)
      @organization = organization
      @coach_client = coach_client
      @performed_by = performed_by
      @type = type.to_s
      @kind = KINDS[@type] or raise Error, :invalid_item_type
      @id = id
      @to_date = Params.date!(to_date)
      @position = parse_position(position)
    end

    def call
      ensure_client!(@organization, @coach_client)
      with_client_lock(@organization, @coach_client) do
        item = self.class.find_item(client, @type, @id)
        from_date = date_of(item)
        check!(item, from_date)
        move(item, from_date)
      end
    end

    private

    def client
      @coach_client.client
    end

    def parse_position(value)
      return nil if value.nil? || value == ""

      position = value.is_a?(Integer) ? value : Integer(value.to_s, 10, exception: false)
      raise Error, :invalid_position unless position.is_a?(Integer) && position >= 0

      position
    end

    def date_of(item)
      plan = item.public_send(@kind[:plan])
      plan.starts_on && item.day && (plan.starts_on + (item.day - 1))
    end

    def check!(item, from_date)
      completed = Completion.exists?(user_id: client.id, kind: @type, entity_id: item.id)
      raise Error, :completed_item if completed
      raise Error, :same_date if from_date == @to_date && (@position.nil? || @position == item.position)
    end

    def move(item, from_date)
      operation = CalendarOperation.create!(organization: @organization, client: client, performed_by: @performed_by,
                                            kind: "move", starts_on: @to_date, ends_on: @to_date)
      plans = PlanWindows.new(client: client, operation: operation, origin: "coach")
      plan = plans.plan_for(@kind[:plan_type], @to_date)
      day = (@to_date - plan.starts_on).to_i + 1
      moved = reposition(item, plan, day)
      operation.update!(payload: { "created" => plans.created.merge("sessions" => [], "meals" => []),
                                   "removed" => { "sessions" => [], "meals" => [] }, "moved" => moved,
                                   "options" => options_payload })
      Result.new(operation: operation,
                 report: { moved: { type: @type, id: item.id, from_date: from_date, to_date: @to_date,
                                    position: item.reload.position },
                           counts: { plans_created: plans.created.values.sum(&:size) } })
    end

    # The date's other items in order, with the moved one inserted at
    # `position` (or last); every row whose place changes is updated and
    # recorded for undo.
    def reposition(item, plan, day)
      others = DatedItems.new(client: client, from: @to_date, to: @to_date)
      siblings = (@type == "session" ? others.sessions_on(@to_date) : others.meals_on(@to_date)).reject { |row| row.id == item.id }
      return [ place(item, plan.id, day, (siblings.map(&:position).max || -1) + 1) ].compact if @position.nil?

      ordered = siblings.insert([ @position, siblings.size ].min, item)
      ordered.each_with_index.filter_map do |row, index|
        row == item ? place(item, plan.id, day, index) : place(row, row.read_attribute(@kind[:plan_key]), row.day, index)
      end
    end

    def place(row, plan_id, day, position)
      from = { "type" => @type, "id" => row.id, "from_plan_id" => row.read_attribute(@kind[:plan_key]),
               "from_day" => row.day, "from_position" => row.position }
      return nil if from.values_at("from_plan_id", "from_day", "from_position") == [ plan_id, day, position ]

      # update_all (no updated_at) so an undo leaves the row exactly as it was.
      @kind[:model].where(id: row.id).update_all(@kind[:plan_key] => plan_id, day: day, position: position)
      from
    end

    def options_payload
      { "type" => @type, "id" => @id, "to_date" => @to_date.iso8601, "position" => @position }
    end
  end
end
