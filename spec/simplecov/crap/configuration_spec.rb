# frozen_string_literal: true

RSpec.describe SimpleCov::Crap::Configuration do
  subject(:config) { described_class.new }

  after { SimpleCov::Crap.reset_configuration! }

  describe "defaults" do
    it "has the documented default values" do
      expect(config.formats).to eq(%i[cli html json])
      expect(config.method_threshold).to eq(30)
      expect(config.file_threshold).to be_nil
      expect(config.file_score).to eq(:sum)
      expect(config.crap_percent_threshold).to be_nil
      expect(config.fail_on_threshold).to be(false)
      expect(config.output_dir).to be_nil
      expect(config.cli_limit).to eq(20)
    end
  end

  describe "SimpleCov::Crap.configure" do
    it "yields the global configuration" do
      SimpleCov::Crap.configure { |c| c.method_threshold = 12 }
      expect(SimpleCov::Crap.configuration.method_threshold).to eq(12)
    end

    it "rejects invalid values as soon as the block returns" do
      expect { SimpleCov::Crap.configure { |c| c.method_threshold = "30" } }
        .to raise_error(ArgumentError, /method_threshold/)
    ensure
      SimpleCov::Crap.reset_configuration!
    end

    it "restores defaults on reset_configuration!" do
      SimpleCov::Crap.configure { |c| c.method_threshold = 12 }
      SimpleCov::Crap.reset_configuration!
      expect(SimpleCov::Crap.configuration.method_threshold).to eq(30)
    end
  end

  describe "#validate!" do
    it "accepts the defaults" do
      expect(config.validate!).to be(config)
    end

    it "normalizes string formats and file_score to symbols" do
      config.formats = %w[json cli]
      config.file_score = "max"
      expect(config.formats).to eq(%i[json cli])
      expect(config.file_score).to eq(:max)
    end

    {
      "an unknown format" => ->(c) { c.formats = [:xml] },
      "an unknown file_score" => ->(c) { c.file_score = :median },
      "a negative method_threshold" => ->(c) { c.method_threshold = -1 },
      "a string method_threshold" => ->(c) { c.method_threshold = "30" },
      "a zero cli_limit" => ->(c) { c.cli_limit = 0 },
      "a non-boolean fail_on_threshold" => ->(c) { c.fail_on_threshold = "yes" }
    }.each do |label, setter|
      it "rejects #{label}" do
        setter.call(config)
        expect { config.validate! }.to raise_error(ArgumentError)
      end
    end

    it "accepts nil file_threshold and a float crap_percent_threshold" do
      config.file_threshold = nil
      config.crap_percent_threshold = 5.0
      expect { config.validate! }.not_to raise_error
    end
  end

  describe "#resolved_output_dir" do
    it "returns output_dir when set" do
      config.output_dir = "/tmp/crap-out"
      expect(config.resolved_output_dir).to eq("/tmp/crap-out")
    end

    it "defaults to crap/ under SimpleCov's coverage path" do
      expect(config.resolved_output_dir).to eq(File.join(SimpleCov.coverage_path, "crap"))
    end
  end
end
