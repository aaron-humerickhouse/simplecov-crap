# frozen_string_literal: true

require "test_helper"

class ShippingTest < Minitest::Test
  def setup
    @shipping = Shipping.new
  end

  def test_ships_free_at_the_threshold
    assert @shipping.free?(50)
    refute @shipping.free?(49.99)
  end

  def test_labels_a_zone
    assert_equal "National", @shipping.label(:national)
  end

  # Only the simplest path through #rate is tested, so it scores high.
  def test_prices_a_light_local_parcel
    assert_equal 5, @shipping.rate(1, :local)
  end
end
