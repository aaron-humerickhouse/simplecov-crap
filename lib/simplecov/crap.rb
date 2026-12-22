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
require_relative "crap/input_builder"
require_relative "crap/output"
require_relative "crap/exit_status"
require_relative "crap/start"
require_relative "formatter/crap_formatter"
require_relative "crap/resultset_loader"
require_relative "crap/cli"

module SimpleCov
  # CRAP (Change Risk Anti-Patterns) scoring on top of SimpleCov coverage.
  module Crap
  end
end

SimpleCov.singleton_class.prepend(SimpleCov::Crap::ExitStatus::Hook)
