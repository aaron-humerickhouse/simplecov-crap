# frozen_string_literal: true

# Coverage must start before the code under test is loaded, so this comes first.
require "simplecov-crap"

# "test_frameworks" keeps test/ out of the report. Set CRAP_FAIL=1 to fail
# the run when a method scores at or above method_threshold.
SimpleCov::Crap.start(
  "test_frameworks",
  method_threshold: 30,
  fail_on_threshold: ENV["CRAP_FAIL"] == "1"
)

require "minitest/autorun"
require "shipping"
