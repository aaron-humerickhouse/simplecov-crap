# frozen_string_literal: true

class Calc
  def add(a, b) = a + b

  def classify(n)
    if n.nil? then :none
    elsif n.negative? then :neg
    elsif n.zero? then :zero
    elsif n > 100 then :big
    else :small
    end
  end
end
