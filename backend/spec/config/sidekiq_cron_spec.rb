# frozen_string_literal: true

require "rails_helper"

RSpec.describe "recurring jobs schedule" do
  it "names existing jobs with valid cron expressions" do
    SIDEKIQ_CRON_SCHEDULE.each_value do |job|
      expect(job["class"].constantize).to be < ApplicationJob
      expect(Fugit.parse_cron(job["cron"])).to be_present
    end
  end
end
