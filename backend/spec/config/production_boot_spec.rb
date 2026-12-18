# frozen_string_literal: true

require "rails_helper"
require "open3"

# Boots the app in a throw-away production process (no DB needed) to catch
# regressions such as the Solid Queue config that kept the image from starting.
RSpec.describe "production configuration" do
  def run_production(code, extra_env = {})
    env = { "RAILS_ENV" => "production", "SECRET_KEY_BASE_DUMMY" => "1" }.merge(extra_env)
    out, err, status = Open3.capture3(env, "bin/rails", "runner", code, chdir: Rails.root.to_s)
    [ out, err, status ]
  end

  it "boots with Sidekiq as the Active Job adapter and no Solid Queue" do
    out, err, status = run_production(
      "puts ActiveJob::Base.queue_adapter_name; puts Rails.application.config.respond_to?(:solid_queue)"
    )
    expect(status).to be_success, err
    expect(out.lines.map(&:strip)).to eq(%w[sidekiq false])
  end

  it "logs JSON lines when RAILS_LOG_FORMAT=json" do
    out, err, status = run_production(
      "Rails.logger.info('boot-check'); puts Rails.logger.formatter.class",
      "RAILS_LOG_FORMAT" => "json"
    )
    expect(status).to be_success, err
    expect(out).to include("Logging::JsonFormatter")
    json_line = out.lines.find { |l| l.start_with?("{") && l.include?("boot-check") }
    expect(JSON.parse(json_line)).to include("message" => "boot-check")
  end

  it "keeps the default formatter without RAILS_LOG_FORMAT" do
    out, err, status = run_production("puts Rails.logger.formatter.class")
    expect(status).to be_success, err
    expect(out).not_to include("Logging::JsonFormatter")
  end
end
