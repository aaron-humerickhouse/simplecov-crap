# frozen_string_literal: true

require "json"

RSpec.describe SimpleCov::Formatter::CrapFormatter do
  let(:workdir) do
    base = File.join(SimpleCov.root, "tmp")
    FileUtils.mkdir_p(base)
    Dir.mktmpdir("formatter", base)
  end
  let(:out_dir) { File.join(workdir, "out") }
  let(:source_path) { File.join(workdir, "calc.rb") }

  before do
    File.write(source_path, ReportFactory::CALC_SOURCE)
    SimpleCov::Crap.configure do |c|
      c.formats = [:json]
      c.output_dir = out_dir
    end
  end

  after do
    SimpleCov::Crap.reset_configuration!
    SimpleCov::Crap::ExitStatus.reset!
    FileUtils.remove_entry(workdir)
  end

  def run_formatter
    result = SimpleCov::Result.new({ source_path => { "lines" => ReportFactory::CALC_LINES.dup } })
    expect { described_class.new.format(result) }.to output(/CRAP report written to/).to_stdout
  end

  it "writes the selected reports" do
    run_formatter
    json = JSON.parse(File.read(File.join(out_dir, "crap.json")))
    classify = json["files"].first["methods"].find { |m| m["name"] == "Calc#classify" }
    expect(classify["score"]).to eq(30.0)
    expect(File.exist?(File.join(out_dir, "index.html"))).to be(false)
  end

  describe "exit status" do
    it "exits 1 when failing on thresholds and the report fails" do
      SimpleCov::Crap.configuration.fail_on_threshold = true
      run_formatter
      expect { SimpleCov::Crap::ExitStatus.apply! }
        .to raise_error(SystemExit) { |e| expect(e.status).to eq(1) }
        .and output(/CRAP thresholds exceeded/).to_stderr
    end

    it "leaves the decision to the final process of a parallel run" do
      # SimpleCov 0.22 formats in every parallel_tests worker, each with only part of the coverage.
      SimpleCov::Crap.configuration.fail_on_threshold = true
      run_formatter
      allow(SimpleCov).to receive(:final_result_process?).and_return(false)
      expect { SimpleCov::Crap::ExitStatus.apply! }.not_to raise_error
    end

    it "does nothing when fail_on_threshold is off" do
      run_formatter
      expect { SimpleCov::Crap::ExitStatus.apply! }.not_to raise_error
    end

    context "when the report can't be built" do
      def run_broken_formatter
        # Bypasses configure's validation, as a later direct assignment would.
        SimpleCov::Crap.configuration.method_threshold = "30"
        result = SimpleCov::Result.new({ source_path => { "lines" => ReportFactory::CALC_LINES.dup } })
        expect { described_class.new.format(result) }.to raise_error(ArgumentError)
      end

      it "exits 1 with fail_on_threshold on, since thresholds can't be checked" do
        SimpleCov::Crap.configuration.fail_on_threshold = true
        run_broken_formatter
        expect { SimpleCov::Crap::ExitStatus.apply! }
          .to raise_error(SystemExit) { |e| expect(e.status).to eq(1) }
          .and output(/could not build the CRAP report.*method_threshold/).to_stderr
      end

      it "does nothing with fail_on_threshold off" do
        run_broken_formatter
        expect { SimpleCov::Crap::ExitStatus.apply! }.not_to raise_error
      end
    end

    it "does nothing when no report was recorded" do
      SimpleCov::Crap.configuration.fail_on_threshold = true
      expect { SimpleCov::Crap::ExitStatus.apply! }.not_to raise_error
    end
  end

  describe "SimpleCov::Crap.start" do
    before { allow(SimpleCov).to receive(:start) }

    it "rejects unknown options before starting SimpleCov" do
      expect { SimpleCov::Crap.start(bogus: 1) }.to raise_error(ArgumentError, /bogus/)
      expect(SimpleCov).not_to have_received(:start)
    end

    it "rejects invalid option values before starting SimpleCov" do
      expect { SimpleCov::Crap.start(formats: [:xml]) }.to raise_error(ArgumentError, /xml/)
      expect(SimpleCov).not_to have_received(:start)
      expect(SimpleCov::Crap.configuration.formats).to eq([:json])
    end

    it "reports whether SimpleCov supports method coverage" do
      expected = SimpleCov::Configuration::SUPPORTED_COVERAGE_CRITERIA.include?(:method)
      expect(SimpleCov::Crap.method_coverage_supported?).to be(expected)
    end

    it "applies options and starts SimpleCov with the CRAP formatter alongside SimpleCov's HTML" do
      SimpleCov::Crap.start(method_threshold: 25)
      expect(SimpleCov::Crap.configuration.method_threshold).to eq(25)
      expect(SimpleCov).to have_received(:start).with(nil)
    end
  end
end
