# frozen_string_literal: true

RSpec.describe SimpleCov::Crap::Score do
  describe ".crap" do
    it "equals complexity for a fully covered method" do
      expect(described_class.crap(1, 1.0)).to eq(1.0)
    end

    it "is complexity squared plus complexity when uncovered" do
      expect(described_class.crap(5, 0.0)).to eq(30.0)
    end

    it "applies the cubed uncovered fraction" do
      expect(described_class.crap(7, 0.25).round(2)).to eq(27.67)
      expect(described_class.crap(10, 0.5)).to eq(22.5)
    end
  end

  describe ".crap_load" do
    it "adds uncovered complexity plus complexity over threshold for crappy methods" do
      expect(described_class.crap_load(5, 0.0, 30).round(2)).to eq(5.17)
      expect(described_class.crap_load(8, 0.0, 30).round(2)).to eq(8.27)
    end

    it "is zero for methods under the threshold" do
      expect(described_class.crap_load(10, 0.5, 30)).to eq(0.0)
    end
  end
end
