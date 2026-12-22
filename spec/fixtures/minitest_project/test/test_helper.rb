# frozen_string_literal: true

require "simplecov"
require "simplecov-crap"

SimpleCov::Crap.configure do |c|
  c.formats = %i[cli json]
  c.output_dir = ENV.fetch("CRAP_OUT")
  c.fail_on_threshold = ENV["CRAP_FAIL"] == "1"
end

SimpleCov.start do
  root File.expand_path("..", __dir__)
  add_filter "/test/"
  formatter SimpleCov::Formatter::MultiFormatter.new([
                                                       SimpleCov::Formatter::SimpleFormatter,
                                                       SimpleCov::Formatter::CrapFormatter
                                                     ])
end

require "minitest/autorun"
require_relative "../lib/calc"
