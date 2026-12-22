# frozen_string_literal: true

require "simplecov"
require_relative "crap/version"
require_relative "crap/configuration"
require_relative "crap/complexity_counter"
require_relative "crap/method_record"
require_relative "crap/method_extractor"

module SimpleCov
  # CRAP (Change Risk Anti-Patterns) scoring on top of SimpleCov coverage.
  module Crap
  end
end
