# frozen_string_literal: true

require "simplecov"
require_relative "crap/version"
require_relative "crap/configuration"
require_relative "crap/complexity_counter"
require_relative "crap/method_record"
require_relative "crap/method_extractor"
require_relative "crap/coverage_calculator"
require_relative "crap/thresholds"
require_relative "crap/score"
require_relative "crap/report"
require_relative "crap/analyzer"
require_relative "crap/reporters/json"
require_relative "crap/reporters/cli"
require_relative "crap/reporters/html"

module SimpleCov
  # CRAP (Change Risk Anti-Patterns) scoring on top of SimpleCov coverage.
  module Crap
  end
end
