# frozen_string_literal: true

module Images
  # Creates or updates an image style (NUTRI-057). Authorization happens
  # before (ImageStylePolicy, or the staff backoffice for global styles).
  #
  # In one transaction:
  #   - the reference images whose attachment ids come in
  #     `remove_reference_image_ids` are dropped (purged after commit) and the
  #     new uploads in `reference_images` are appended to the kept ones;
  #   - saved as active, the previous active style of the same scope
  #     (organization or global) and item kind is deactivated first.
  # The style's `organization` and `created_by` are set by the caller on a
  # new record; `params` never change them. → Result: `style` (with i18n
  # errors when invalid) and `success?`.
  class SaveStyle
    ATTRIBUTES = %i[name item_kind provider model base_prompt negative_prompt aspect_ratio style_url seed active].freeze

    Result = Data.define(:style) do
      def success?
        style.persisted? && style.errors.empty?
      end
    end

    def self.call(style:, params:)
      new(style, params).call
    end

    def initialize(style, params)
      @style = style
      @params = params.to_h.with_indifferent_access
    end

    def call
      @style.assign_attributes(attributes)
      assign_reference_images
      ImageStyle.transaction do
        deactivate_previous if @style.active?
        raise ActiveRecord::Rollback unless @style.save
      end
      Result.new(style: @style)
    end

    private

    def attributes
      attributes = @params.slice(*ATTRIBUTES)
      attributes[:seed] = attributes[:seed].presence if attributes.key?(:seed)
      attributes[:style_url] = attributes[:style_url].presence if attributes.key?(:style_url)
      attributes[:negative_prompt] = attributes[:negative_prompt].presence if attributes.key?(:negative_prompt)
      attributes
    end

    # Kept blobs + new uploads; assigning the full list detaches (and
    # purges) the removed ones when the style is saved.
    def assign_reference_images
      removed = Array(@params[:remove_reference_image_ids]).map(&:to_s)
      uploads = Array(@params[:reference_images]).compact_blank
      return if removed.empty? && uploads.empty?

      kept = @style.reference_images.attachments.reject { |attachment| removed.include?(attachment.id.to_s) }
      @style.reference_images = kept.map(&:blob) + uploads
    end

    def deactivate_previous
      scope = @style.organization_id ? ImageStyle.where(organization_id: @style.organization_id) : ImageStyle.global
      scope = scope.where.not(id: @style.id) if @style.persisted?
      scope.active.where(item_kind: @style.item_kind).update_all(active: false, updated_at: Time.current)
    end
  end
end
