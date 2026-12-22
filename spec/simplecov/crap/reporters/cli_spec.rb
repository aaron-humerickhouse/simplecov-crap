# frozen_string_literal: true

require "stringio"

RSpec.describe SimpleCov::Crap::Reporters::Cli do
  let(:config) { SimpleCov::Crap::Configuration.new }
  let(:report) { ReportFactory.calc_report(config: config) }

  def render(report, color: false, limit: 20)
    described_class.new(report, color: color, limit: limit).render
  end

  def table_rows(output)
    output.split(/^Violations$/).first.lines.select { |l| l.include?(".rb:") }
  end

  it "starts with a summary block" do
    output = render(report)
    expect(output.lines.first).to match(/CRAP/)
    ["Methods: 2", "Crappy methods: 1", "CRAP %: 50.0", "CRAP load: 5.17", "Total CRAP: 31.0",
     "Average CRAP: 15.5"].each do |fragment|
      expect(output).to include(fragment)
    end
  end

  it "prints a table of methods, worst first" do
    output = render(report)
    header = output.lines.find { |l| l.include?("Score") }
    %w[Score Complexity Coverage Method Location].each { |col| expect(header).to include(col) }
    rows = table_rows(output)
    expect(rows.size).to eq(2)
    expect(rows.first).to include("Calc#classify").and include("lib/calc.rb:5").and include("0.0%")
    expect(rows.last).to include("Calc#one").and include("100.0%")
  end

  it "limits rows and says how many were left out" do
    output = render(report, limit: 1)
    expect(table_rows(output).size).to eq(1)
    expect(output).to match(/1 more method\(s\)/)
  end

  it "colors crappy rows red only when color is on" do
    colored = render(report, color: true)
    expect(colored.lines.find { |l| l.include?("Calc#classify") }).to start_with("\e[31m").and include("\e[0m")
    expect(render(report)).not_to include("\e[")
  end

  it "lists violations when the report is failing" do
    config.file_threshold = 30
    config.crap_percent_threshold = 10.0
    output = render(report)
    section = output[output.index("Violations")..]
    expect(section).to include("Calc#classify").and include("30.0 >= 30")
    expect(section).to include("lib/calc.rb").and include("31.0 > 30")
    expect(section).to include("CRAP % 50.0 > 10.0")
  end

  it "has no violations section when nothing fails" do
    config.method_threshold = 1_000
    expect(render(ReportFactory.calc_report(config: config))).not_to include("Violations")
  end

  it "lists skipped files" do
    skipped = [SimpleCov::Crap::Skipped.new(path: "app/views/x.html.erb", reason: "parse error")]
    output = render(ReportFactory.calc_report(skipped: skipped))
    expect(output[output.index("Skipped")..]).to include("app/views/x.html.erb (parse error)")
  end

  it "truncates long method names" do
    name = "A#{'b' * 80}"
    report = ReportFactory.build(files: { "lib/long.rb" => ["class #{name}\n  def m\n    1\n  end\nend\n", [1, 1, 1]] })
    row = table_rows(render(report)).first
    expect(row).to include("…")
    expect(row).not_to include(name)
  end

  describe ".color?" do
    let(:tty) { instance_double(IO, tty?: true) }

    it "is off for non-tty output" do
      expect(described_class.color?(StringIO.new, {})).to be(false)
    end

    it "is off when NO_COLOR is set" do
      expect(described_class.color?(tty, { "NO_COLOR" => "1" })).to be(false)
    end

    it "is on for a tty without NO_COLOR" do
      expect(described_class.color?(tty, {})).to be(true)
      expect(described_class.color?(tty, { "NO_COLOR" => "" })).to be(true)
    end
  end
end
