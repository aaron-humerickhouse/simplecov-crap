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

  describe "summary card tooltips" do
    def tip(id)
      html[%r{<div class="tip" role="tooltip" id="#{id}">(.*?)</div>}m, 1]
    end

    it "gives every card a tooltip that keyboard focus also opens" do
      ids = html.scan(/<div class="card[^"]*" tabindex="0" aria-describedby="([^"]+)"/).flatten
      expect(ids).to eq(%w[tip-methods tip-crappy tip-crap-percent tip-crap-load tip-total-crap tip-worst
                           tip-file-violations])
      ids.each { |id| expect(tip(id)).not_to be_nil }
    end

    it "explains each figure using this report's thresholds and data" do
      expect(tip("tip-crappy")).to include("at or above the method threshold (30)")
      expect(tip("tip-crap-percent")).to include("crappy methods ÷ methods").and include("No CRAP % threshold")
      expect(tip("tip-crap-load")).to include("complexity × (1 − coverage) + complexity ÷ 30")
      expect(tip("tip-worst")).to include("Calc#classify").and include("lib/calc.rb:5")
      expect(tip("tip-file-violations")).to include("No file threshold")
    end

    it "states the thresholds when they are set" do
      config = SimpleCov::Crap::Configuration.new
      config.crap_percent_threshold = 5
      config.file_threshold = 100
      config.file_score = :max
      html = described_class.new(ReportFactory.calc_report(config: config)).render
      expect(html).to include("Fails when CRAP % is above 5")
      expect(html).to include("scoring above the file threshold (100)").and include("highest method score")
    end
  end

  describe "methods and files views" do
    def tab(name)
      html[%r{<button[^>]*id="tab-#{name}"[^>]*>.*?</button>}m]
    end

    def panel(name)
      html[/<section[^>]*id="view-#{name}"[^>]*>/]
    end

    it "puts Methods and Files side by side as tabs, with counts, Methods selected" do
      tablist = html[%r{<div class="tabs" role="tablist"[^>]*>.*?</div>}m]
      expect(tablist.index('id="tab-methods"')).to be < tablist.index('id="tab-files"')
      expect(tab("methods")).to include('role="tab"').and include('aria-selected="true"').and include("Methods")
      expect(tab("methods")).to match(/class="count">2</)
      expect(tab("files")).to include('aria-selected="false"').and include('tabindex="-1"').and include("Files")
      expect(tab("files")).to match(/class="count">1</)
    end

    it "shows the methods view and hides the files view until its tab is chosen" do
      expect(panel("methods")).to include('role="tabpanel"').and include('aria-labelledby="tab-methods"')
      expect(panel("methods")).not_to include("hidden")
      expect(panel("files")).to include('aria-labelledby="tab-files"').and include("hidden")
      expect(html).to include('aria-controls="view-methods"').and include('aria-controls="view-files"')
    end

    it "keeps both views when JavaScript is off" do
      expect(html).to match(/<noscript><style>[^<]*\[role="tabpanel"\]\[hidden\][^<]*display: block/m)
    end

    it "switches views by click and arrow keys" do
      expect(html).to include('querySelectorAll("[role=tab]")')
      expect(html).to include("ArrowRight").and include("ArrowLeft")
    end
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
