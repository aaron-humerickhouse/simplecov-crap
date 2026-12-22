# frozen_string_literal: true

RSpec.describe Calc do
  it "adds" do
    expect(Calc.new.add(1, 2)).to eq(3)
  end

  it "fails on demand" do
    expect(ENV["FIXTURE_FAIL"]).not_to eq("1")
  end
end
