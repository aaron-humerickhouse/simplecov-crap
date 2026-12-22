# frozen_string_literal: true

RSpec.describe SimpleCov::Crap::Thresholds do
  it "flags a method at or above its threshold" do
    expect(described_class.method_violation?(30.0, 30)).to be(true)
    expect(described_class.method_violation?(29.99, 30)).to be(false)
  end

  it "flags a file only above its threshold" do
    expect(described_class.file_violation?(100.0, 100)).to be(false)
    expect(described_class.file_violation?(100.01, 100)).to be(true)
  end

  it "flags CRAP % only above its threshold" do
    expect(described_class.crap_percent_violation?(5.0, 5.0)).to be(false)
    expect(described_class.crap_percent_violation?(5.01, 5.0)).to be(true)
  end

  it "never flags when the threshold is nil" do
    expect(described_class.method_violation?(1_000.0, nil)).to be(false)
    expect(described_class.file_violation?(1_000.0, nil)).to be(false)
    expect(described_class.crap_percent_violation?(100.0, nil)).to be(false)
  end
end
