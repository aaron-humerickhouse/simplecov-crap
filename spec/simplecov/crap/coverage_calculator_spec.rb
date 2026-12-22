# frozen_string_literal: true

RSpec.describe SimpleCov::Crap::CoverageCalculator do
  def record(start_line, end_line, endless: false, excluded: [])
    SimpleCov::Crap::MethodRecord.new(name: "X#m", start_line: start_line, end_line: end_line, complexity: 1,
                                      endless: endless, excluded_ranges: excluded)
  end

  def coverage(lines, method)
    described_class.coverage(lines: lines, method: method)
  end

  # Method on lines 2-6: def on 2, body 3-5, end on 6.
  let(:multi_line) { record(2, 6) }

  it "counts covered body lines over relevant body lines, ignoring the def line" do
    expect(coverage([1, 1, 1, 1, 0, nil, nil], multi_line)).to eq(2.0 / 3)
  end

  it "gives an uncalled method no credit for its def line" do
    expect(coverage([1, 1, 0, 0, 0, nil, nil], multi_line)).to eq(0.0)
  end

  it "treats a multi-line method with no relevant body lines as covered" do
    expect(coverage([1, nil], record(1, 2))).to eq(1.0)
  end

  describe "single-line methods" do
    let(:one_liner) { record(1, 1, endless: true) }

    it "is uncovered when the line was only hit by loading the file" do
      expect(coverage([1], one_liner)).to eq(0.0)
    end

    it "is covered when the line was hit at least twice" do
      expect(coverage([2], one_liner)).to eq(1.0)
    end

    it "is covered when the line is not relevant" do
      expect(coverage([nil], one_liner)).to eq(1.0)
    end
  end

  describe "multi-line endless methods" do
    let(:endless) { record(1, 2, endless: true) }

    it "counts the last line as body" do
      expect(coverage([1, 0], endless)).to eq(0.0)
      expect(coverage([1, 3], endless)).to eq(1.0)
    end
  end

  it "ignores lines belonging to nested defs" do
    outer = record(1, 7, excluded: [3..5])
    expect(coverage([1, 1, 1, 0, 0, 1, nil], outer)).to eq(1.0)
  end

  it "treats lines past the end of stale coverage data as irrelevant" do
    expect(coverage([1, 1, 1], multi_line)).to eq(1.0)
  end
end
