# frozen_string_literal: true

require_relative "test_helper"

class CalcTest < Minitest::Test
  def test_add
    assert_equal 3, Calc.new.add(1, 2)
  end

  def test_fails_on_demand
    refute_equal "1", ENV.fetch("FIXTURE_FAIL", nil)
  end
end
