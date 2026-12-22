# frozen_string_literal: true

# Prices a parcel. The tests are deliberately uneven so the CRAP report has
# something to show:
# - free? and label are simple and tested: low scores.
# - rate is branchy and only its simplest path is tested: a middling score.
# - customs_fee is branchy and never tested: crappy (at or above 30).
class Shipping
  FREE_OVER = 50

  def free?(order_total) = order_total >= FREE_OVER

  def label(zone)
    zone.to_s.capitalize
  end

  def rate(weight, zone, express: false)
    base =
      case zone
      when :local then 5
      when :national then 10
      when :international then 25
      else raise ArgumentError, "unknown zone: #{zone}"
      end
    base += 2 * (weight - 1) if weight > 1
    base *= 2 if express
    base += 15 if express && zone == :international
    base
  end

  def customs_fee(value, country, gift: false)
    return 0 if gift && value < 100

    rate =
      case country
      when "US" then 0.05
      when "CA", "MX" then 0.0
      when "GB" then 0.2
      else 0.1
      end
    fee = value * rate
    fee < 5 ? 5 : fee.round(2)
  end
end
