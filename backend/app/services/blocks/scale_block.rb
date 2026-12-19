# frozen_string_literal: true

module Blocks
  # Scales a meal or nutrition day block's servings to a kcal target
  # (NUTRI-047) with Nutrition::ScaleServings. Authorization happens before
  # (copy → create, in place → update).
  #
  #   - default: a draft copy in `organization` (Blocks::DuplicateBlock,
  #     `copied_from_id`; the source may be a global template, NUTRI-114)
  #     named "%{name} · %{kcal} kcal" with the scaled servings; the
  #     original is untouched.
  #   - in_place (own blocks only: LibraryItemPolicy#update? refuses a
  #     global one): locks the block, checks `expected_version`, updates the
  #     servings of its rows and increments `version`.
  #   Either way the result's `target` (NUTRI-052) gets kcal = target_kcal
  #   and its macro targets scaled by the same ratio
  #   (Nutrition::BlockTarget.scale).
  #
  # Errors (ActiveRecord::RecordInvalid on the block → 422): a week or a
  # training block (`kind` not_supported: a week's days are shared), a
  # target that isn't an integer in TARGET_RANGE (`base`
  # target_kcal_out_of_range), a block without kcal (`recipes` no_kcal); a
  # scaled serving above BlockRecipe::MAX_SERVINGS fails on the row.
  # Blocks::StaleVersion → 409.
  class ScaleBlock
    TARGET_RANGE = (100..10_000)

    def self.call(block, organization:, user:, target_kcal:, in_place: false, expected_version: nil)
      new(block, organization: organization, user: user, target_kcal: target_kcal, in_place: in_place,
                 expected_version: expected_version).call
    end

    def initialize(block, organization:, user:, target_kcal:, in_place:, expected_version:)
      @block = block
      @organization = organization
      @user = user
      @target = Integer(target_kcal.to_s, 10, exception: false) unless target_kcal.is_a?(Float)
      @in_place = in_place
      @expected_version = expected_version
    end

    def call
      fail_with(:kind, :not_supported) unless @block.recipe_leaf?
      fail_with(:base, :target_kcal_out_of_range) unless TARGET_RANGE.cover?(@target)

      ActiveRecord::Base.transaction { @in_place ? scale_in_place : scaled_copy }
    end

    private

    def scaled_copy
      copy = DuplicateBlock.call(@block, organization: @organization, user: @user, recipe_servings: scaled_servings)
      copy.update!(name: scaled_name, target: scaled_target)
      copy
    end

    def scale_in_place
      @block.reload(lock: true)
      ExpectedVersion.check!(@block, @expected_version)
      servings = scaled_servings
      @block.block_recipes.reset.each { |row| row.update!(servings: servings.fetch(row.id)) }
      @block.update!(version: @block.version + 1, target: scaled_target)
      @block
    end

    # { row id => scaled servings }
    def scaled_servings
      query = NutritionQuery.new([ @block ])
      rows = query.rows(@block.id)
      values = Nutrition::ScaleServings.call(servings: rows.map(&:servings), current_kcal: query.totals(@block.id).raw[:kcal],
                                             target_kcal: @target)
      rows.map(&:id).zip(values).to_h
    rescue Nutrition::ScaleServings::NoKcal
      fail_with(:recipes, :no_kcal)
    end

    def scaled_target
      Nutrition::BlockTarget.scale(@block.target, @target)
    end

    # Keeps the kcal suffix whole within the name's 120 characters.
    def scaled_name
      room = Block::MAX_NAME_LENGTH - I18n.t("blocks.scaled_name", name: "", kcal: @target).length
      I18n.t("blocks.scaled_name", name: @block.name.truncate(room, omission: "…"), kcal: @target)
    end

    def fail_with(attribute, error)
      @block.errors.add(attribute, error, min: TARGET_RANGE.min, max: TARGET_RANGE.max)
      raise ActiveRecord::RecordInvalid, @block
    end
  end
end
