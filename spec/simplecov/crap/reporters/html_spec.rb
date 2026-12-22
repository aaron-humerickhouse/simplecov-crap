# frozen_string_literal: true

RSpec.describe SimpleCov::Crap::Reporters::Html do
  let(:report) { ReportFactory.calc_report }
  let(:html) { described_class.new(report).render }

  describe ".band" do
    it "is low up to 10, high at or above the threshold, medium between" do
      expect(described_class.band(10, 30)).to eq("low")
      expect(described_class.band(10.01, 30)).to eq("medium")
      expect(described_class.band(29.99, 30)).to eq("medium")
      expect(described_class.band(30, 30)).to eq("high")
    end
  end

  it "is a complete, self-contained document" do
    expect(html).to start_with("<!DOCTYPE html>")
    expect(html.rstrip).to end_with("</html>")
    expect(html).not_to include("<link")
    expect(html).not_to match(/src=["']https?:/)
    expect(html).not_to match(/href=["']https?:/)
    expect(html).not_to include("@import")
  end

  it "shows summary cards for the project figures" do
    ["CRAP %", "CRAP load", "Total CRAP"].each { |label| expect(html).to include(label) }
    expect(html).to include("50.0").and include("5.17").and include("31.0")
  end

  it "has a sortable methods table with one row per method" do
    expect(html.scan("<tr data-score=").size).to eq(2)
    expect(html).to include('data-score="30.0"')
    expect(html.scan("<th data-sort=").size).to be >= 5
  end

  it "links each file to its source view" do
    expect(html).to include('href="#file-0"')
    expect(html).to include('id="file-0"')
  end

  it "marks each def line with its score and band" do
    source_view = html[html.index('id="file-0"')..]
    expect(source_view).to match(/<tr class="line high"[^>]*>.*?30\.0/m)
    expect(source_view).to match(/<tr class="line low"[^>]*>.*?1\.0/m)
  end

  it "escapes source code" do
    src = "class E\n  def m\n    x = \"</script><b>&\"\n  end\nend\n"
    report = ReportFactory.build(files: { "lib/e.rb" => [src, [1, 1, 1, nil, nil]] })
    html = described_class.new(report).render
    expect(html).to include("&lt;/script&gt;&lt;b&gt;&amp;")
    expect(html).not_to include("</script><b>")
    expect(html.rstrip).to end_with("</html>")
  end

  context "when the locale isn't UTF-8 (LANG=C)" do
    around do |example|
      previous = Encoding.default_external
      Encoding.default_external = Encoding::US_ASCII
      example.run
    ensure
      Encoding.default_external = previous
    end

    it "renders UTF-8 source, and replaces bytes that aren't valid UTF-8" do
      src = "# caf\u00e9\nclass E\n  def m\n    \"\xFF\"\n  end\nend\n".b
      report = ReportFactory.build(files: { "lib/e.rb" => [src, [nil, 1, 1, 1, nil, nil]] })
      html = described_class.new(report).render
      expect(html.encoding).to eq(Encoding::UTF_8)
      expect(html).to include("caf\u00e9")
      expect(html).to include("E#m")
    end
  end

  it "renders a report with no methods" do
    html = described_class.new(ReportFactory.empty_report).render
    expect(html).to include("CRAP %")
    expect(html).to include("0.0")
    expect(html).to include("No methods found")
  end

  it "writes index.html into the directory" do
    Dir.mktmpdir do |dir|
      path = described_class.new(report).write(File.join(dir, "crap"))
      expect(path).to eq(File.join(dir, "crap", "index.html"))
      expect(File.read(path)).to eq(html)
    end
  end
end
