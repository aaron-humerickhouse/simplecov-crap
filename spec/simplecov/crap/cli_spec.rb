# frozen_string_literal: true

require "stringio"
require "json"
require "open3"

RSpec.describe SimpleCov::Crap::CLI do
  let(:fixture_root) { File.join(FixtureRunner::FIXTURES, "resultset") }
  let(:stdout) { StringIO.new }
  let(:stderr) { StringIO.new }
  let(:out_dir) { Dir.mktmpdir }

  after { FileUtils.remove_entry(out_dir) }

  def run(*args)
    described_class.new(args, stdout: stdout, stderr: stderr).run
  end

  def base_args
    ["--root", fixture_root, "--path-prefix", "/ci/build=#{fixture_root}", "--output", out_dir]
  end

  it "writes the requested reports from a stored resultset and returns 0" do
    expect(run(*base_args, "--format", "json")).to eq(0)
    json = JSON.parse(File.read(File.join(out_dir, "crap.json")))
    classify = json["files"].first["methods"].find { |m| m["name"] == "Calc#classify" }
    expect(classify["coverage"]).to be > 0.0
    expect(File.exist?(File.join(out_dir, "index.html"))).to be(false)
  end

  it "prints the terminal report by default" do
    expect(run(*base_args)).to eq(0)
    expect(stdout.string).to include("Total CRAP")
    expect(File.exist?(File.join(out_dir, "index.html"))).to be(true)
  end

  it "returns 1 when --fail is given and thresholds are exceeded" do
    expect(run(*base_args, "--format", "json", "--method-threshold", "1", "--fail")).to eq(1)
    expect(stderr.string).to include("CRAP thresholds exceeded")
  end

  it "returns 0 when thresholds are exceeded without --fail" do
    expect(run(*base_args, "--format", "json", "--method-threshold", "1")).to eq(0)
  end

  it "honours file and CRAP % thresholds" do
    expect(run(*base_args, "--format", "json", "--file-threshold", "1", "--file-score", "max", "--fail")).to eq(1)
    expect(run(*base_args, "--format", "json", "--method-threshold", "1000", "--crap-percent-threshold", "0",
               "--fail")).to eq(0)
  end

  it "returns 2 when the resultset is missing" do
    expect(run("--resultset", "/nope/.resultset.json", "--root", fixture_root)).to eq(2)
    expect(stderr.string).to include("/nope/.resultset.json")
  end

  [%w[--format xml], %w[--file-score median], %w[--bogus], %w[--method-threshold abc]].each do |bad|
    it "returns 2 for #{bad.join(' ')}" do
      expect(run(*base_args, *bad)).to eq(2)
      expect(stderr.string).not_to be_empty
    end
  end

  it "prints the version" do
    expect(run("--version")).to eq(0)
    expect(stdout.string).to include(SimpleCov::Crap::VERSION)
  end

  it "prints help" do
    expect(run("--help")).to eq(0)
    expect(stdout.string).to include("--resultset").and include("--path-prefix")
  end

  it "never runs SimpleCov's exit tasks, even when the project's .simplecov starts SimpleCov" do
    Dir.mktmpdir do |project|
      FileUtils.cp_r(Dir.glob(File.join(fixture_root, "*")), project)
      FileUtils.cp_r(File.join(fixture_root, "coverage"), project)
      File.write(File.join(project, ".simplecov"), "SimpleCov.start\n")
      resultset = File.join(project, "coverage", ".resultset.json")
      before = File.binread(resultset)

      exe = File.join(FixtureRunner::GEM_ROOT, "exe", "simplecov-crap")
      env = { "BUNDLE_GEMFILE" => File.join(FixtureRunner::GEM_ROOT, "Gemfile") }
      _out, err, status = Open3.capture3(env, "bundle", "exec", "ruby", exe, "--path-prefix", "/ci/build=#{project}",
                                         "--format", "json", "--output", File.join(project, "crap"), chdir: project)

      expect(status.exitstatus).to eq(0), err
      expect(File.exist?(File.join(project, "crap", "crap.json"))).to be(true)
      expect(File.binread(resultset)).to eq(before)
      expect(File.exist?(File.join(project, "coverage", "index.html"))).to be(false)
    end
  end
end
