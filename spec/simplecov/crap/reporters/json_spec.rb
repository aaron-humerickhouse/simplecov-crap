# frozen_string_literal: true

require "json"

RSpec.describe SimpleCov::Crap::Reporters::Json do
  let(:skipped) { [SimpleCov::Crap::Skipped.new(path: "app/views/x.html.erb", reason: "parse error")] }
  let(:report) { ReportFactory.calc_report(skipped: skipped) }
  let(:hash) { described_class.new(report).to_h }

  it "has exactly the documented top-level keys" do
    expect(hash.keys).to eq(%w[schema_version generated_at thresholds skipped summary files])
    expect(hash["schema_version"]).to eq(1)
    expect(hash["generated_at"]).to match(/\A\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z\z/)
  end

  it "reports the thresholds in effect" do
    expect(hash["thresholds"]).to eq("method" => 30, "file" => nil, "file_score" => "sum", "crap_percent" => nil)
  end

  it "reports the summary" do
    expect(hash["summary"]).to eq(
      "files" => 1, "methods" => 2, "crappy_methods" => 1, "crap_percent" => 50.0, "crap_load" => 5.17,
      "total_crap" => 31.0, "average" => 15.5, "max" => 30.0, "method_violations" => 1,
      "file_violations" => 0, "crap_percent_violation" => false
    )
  end

  it "reports files and methods without source lines" do
    file = hash["files"].first
    expect(file.keys).to eq(%w[path score crap_load violation methods])
    expect(file).to include("path" => "lib/calc.rb", "score" => 31.0, "crap_load" => 5.17, "violation" => false)
    classify = file["methods"].find { |m| m["name"] == "Calc#classify" }
    expect(classify).to eq(
      "name" => "Calc#classify", "line" => 5, "end_line" => 12, "complexity" => 5, "coverage" => 0.0,
      "score" => 30.0, "crap_load" => 5.17, "violation" => true
    )
  end

  it "lists skipped files" do
    expect(hash["skipped"]).to eq([{ "path" => "app/views/x.html.erb", "reason" => "parse error" }])
  end

  it "writes crap.json into the directory, creating it" do
    Dir.mktmpdir do |dir|
      target = File.join(dir, "nested", "crap")
      path = described_class.new(report).write(target)
      expect(path).to eq(File.join(target, "crap.json"))
      expect(JSON.parse(File.read(path))).to eq(hash)
    end
  end
end
