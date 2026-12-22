# frozen_string_literal: true

require "simplecov-crap"

SimpleCov::Crap.start(formats: %i[cli json], output_dir: ENV.fetch("CRAP_OUT"),
                      fail_on_threshold: ENV["CRAP_FAIL"] == "1") do
  root File.expand_path("..", __dir__)
  add_filter "/spec/"
end

require_relative "../lib/calc"
