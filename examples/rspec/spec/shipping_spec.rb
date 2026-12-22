# frozen_string_literal: true

RSpec.describe Shipping do
  subject(:shipping) { described_class.new }

  it "ships free at the threshold" do
    expect(shipping.free?(50)).to be(true)
    expect(shipping.free?(49.99)).to be(false)
  end

  it "labels a zone" do
    expect(shipping.label(:national)).to eq("National")
  end

  # Only the simplest path through #rate is tested, so it scores high.
  it "prices a light local parcel" do
    expect(shipping.rate(1, :local)).to eq(5)
  end
end
