# frozen_string_literal: true

require "json"
require "time"
require "active_support/tagged_logging"

module Logging
  # One JSON object per log line (enabled in production with RAILS_LOG_FORMAT=json).
  # Keeps ActiveSupport::TaggedLogging semantics: tags (the request id) go in `tags`.
  class JsonFormatter < ::Logger::Formatter
    include ActiveSupport::TaggedLogging::Formatter

    def call(severity, time, progname, message)
      payload = {
        time: time.utc.iso8601(3),
        level: severity,
        message: format_message(message).to_s.strip
      }
      payload[:progname] = progname if progname
      tags = current_tags
      payload[:tags] = tags if tags.any?
      "#{payload.to_json}\n"
    end

    private

    def format_message(message)
      case message
      when String then message
      when Exception then "#{message.class}: #{message.message}"
      else message.inspect
      end
    end
  end
end
