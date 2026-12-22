# frozen_string_literal: true

require "stringio"

RSpec.describe SimpleCov::Crap::Analyzer do
  let(:calc_source) do
    <<~RUBY
      class Calc
        def one
          1
        end
        def classify(n)
          if n.nil? then :none
          elsif n < 0 then :neg
          elsif n == 0 then :zero
          elsif n > 100 then :big
          else :small
          end
        end
      end
    RUBY
  end
  let(:calc_lines) { [1, 1, 1, nil, 1, 0, 0, 0, 0, 0, nil, nil, nil] }

  let(:root) { Dir.mktmpdir }
  let(:warn_io) { StringIO.new }
  let(:config) { SimpleCov::Crap::Configuration.new }

  after { FileUtils.remove_entry(root) }

  def write(relative, source)
    path = File.join(root, relative)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, source)
    path
  end

  def analyze(inputs)
    described_class.new(config: config, root: root, warn_io: warn_io).analyze(inputs: inputs)
  end

  def calc_report
    path = write("lib/calc.rb", calc_source)
    analyze([SimpleCov::Crap::FileInput.new(path: path, lines: calc_lines)])
  end

  it "scores each method and the file" do
    report = calc_report
    file = report.files.first
    expect(file.path).to eq("lib/calc.rb")
    one, classify = file.method_scores
    expect([one.name, one.score, one.coverage, one.crappy]).to eq(["Calc#one", 1.0, 1.0, false])
    expect([classify.name, classify.complexity, classify.coverage, classify.score, classify.crappy])
      .to eq(["Calc#classify", 5, 0.0, 30.0, true])
    expect(classify.crap_load).to eq(5.17)
    expect(one.crap_load).to eq(0.0)
    expect(file.score).to eq(31.0)
    expect(file.crap_load).to eq(5.17)
    expect(file.source_lines.first).to eq("class Calc")
  end

  it "summarizes the project" do
    summary = calc_report.summary
    expect(summary.to_h).to eq(
      files: 1, method_count: 2, crappy_methods: 1, crap_percent: 50.0, crap_load: 5.17, total_crap: 31.0,
      average: 15.5, max_score: 30.0, method_violations: 1, file_violations: 0, crap_percent_violation: false
    )
  end

  it "aggregates file scores by average or max when configured" do
    config.file_score = :average
    expect(calc_report.files.first.score).to eq(15.5)
    config.file_score = :max
    expect(calc_report.files.first.score).to eq(30.0)
  end

  it "flags a file only when its score is above file_threshold" do
    config.file_threshold = 31
    expect(calc_report.files.first.violation).to be(false)
    config.file_threshold = 30
    report = calc_report
    expect(report.files.first.violation).to be(true)
    expect(report.summary.file_violations).to eq(1)
  end

  it "flags CRAP % only above crap_percent_threshold" do
    config.method_threshold = 1_000
    expect(calc_report.failing?).to be(false)
    config.method_threshold = 30
    config.crap_percent_threshold = 50.0
    expect(calc_report.summary.crap_percent_violation).to be(false)
    config.crap_percent_threshold = 49.0
    report = calc_report
    expect(report.summary.crap_percent_violation).to be(true)
    expect(report.failing?).to be(true)
  end

  it "lists crappy methods with their files, worst first" do
    report = calc_report
    expect(report.crappy_methods.map { |file, method| [file.path, method.name] })
      .to eq([["lib/calc.rb", "Calc#classify"]])
  end

  it "skips files that fail to parse, warns, and still scores the rest" do
    bad = write("app/views/x.html.erb", "<% if x %>hi<% end %>")
    good = write("lib/calc.rb", calc_source)
    report = analyze([
                       SimpleCov::Crap::FileInput.new(path: bad, lines: [1]),
                       SimpleCov::Crap::FileInput.new(path: good, lines: calc_lines)
                     ])
    expect(report.skipped.map(&:to_h)).to eq([{ path: "app/views/x.html.erb", reason: "parse error" }])
    expect(warn_io.string).to include("app/views/x.html.erb")
    expect(report.files.map(&:path)).to eq(["lib/calc.rb"])
  end

  it "carries skipped entries passed in by the caller" do
    gone = SimpleCov::Crap::Skipped.new(path: "lib/gone.rb", reason: "source not found")
    report = described_class.new(config: config, root: root, warn_io: warn_io).analyze(inputs: [], skipped: [gone])
    expect(report.skipped).to eq([gone])
  end

  it "handles a project with no methods" do
    path = write("lib/consts.rb", "X = 1\n")
    report = analyze([SimpleCov::Crap::FileInput.new(path: path, lines: [1])])
    expect(report.summary.to_h).to include(method_count: 0, crap_percent: 0.0, average: 0.0, max_score: 0.0,
                                           total_crap: 0.0)
    expect(report.files.first.score).to eq(0.0)
    expect(report.failing?).to be(false)
  end

  it "sorts files by score, worst first" do
    calm = write("lib/a_calm.rb", "class A\n  def x\n    1\n  end\nend\n")
    calc = write("lib/calc.rb", calc_source)
    report = analyze([
                       SimpleCov::Crap::FileInput.new(path: calm, lines: [1, 1, 1, nil, nil]),
                       SimpleCov::Crap::FileInput.new(path: calc, lines: calc_lines)
                     ])
    expect(report.files.map(&:path)).to eq(["lib/calc.rb", "lib/a_calm.rb"])
  end

  it "rounds every reported number to 2 decimals" do
    path = write("lib/third.rb", "class T\n  def m(a)\n    a ? 1 : 2\n    b = 1\n    c = 2\n  end\nend\n")
    report = analyze([SimpleCov::Crap::FileInput.new(path: path, lines: [1, 1, 1, 0, 0, nil, nil])])
    method = report.files.first.method_scores.first
    expect(method.coverage).to eq(0.33)
    expect(method.score).to eq(3.19)
  end
end
