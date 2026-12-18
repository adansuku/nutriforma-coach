# frozen_string_literal: true

module PlanPdf
  # Reads a client's plan between two dates into plain data
  # (PlanPdf::Content) for PlanPdf::Renderer (NUTRI-039). The only part of the
  # PDF that touches Active Record; the same document serves the coach panel
  # and the athlete's app.
  #
  # Raises PlanPdf::Error `nothing_planned` when the range has no session
  # (rest aside) nor meal of the part asked for.
  class Document
    DAYS_PER_WEEK = 7

    def self.call(client:, request:)
      new(client: client, request: request).call
    end

    def initialize(client:, request:)
      @client = client
      @request = request
      @items = Items.new(client: client, request: request)
    end

    def call
      raise Error, :nothing_planned unless @items.any?

      Content.new(request: @request, generated_on: Time.zone.today, header: Header.new(@client).call, weeks: weeks)
    end

    private

    def weeks
      (@request.from..@request.to).each_slice(DAYS_PER_WEEK).with_index(1).map do |dates, number|
        days = dates.map { |date| day(date) }
        Content::Week.new(number: number, from: dates.first, to: dates.last, days: days, shopping: ShoppingList.call(days))
      end
    end

    def day(date)
      Content::Day.new(date: date, training: (training.on(date) if @request.training?),
                       nutrition: (nutrition.on(date) if @request.nutrition?))
    end

    def training
      @training ||= TrainingDays.new(@items)
    end

    def nutrition
      @nutrition ||= NutritionDays.new(@items)
    end
  end
end
