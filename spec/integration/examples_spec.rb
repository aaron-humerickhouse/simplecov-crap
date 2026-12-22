# frozen_string_literal: true

require "open3"
require "json"
require "tmpdir"
require "fileutils"

# Keeps examples/ honest: each example runs as documented in examples/README.md.
RSpec.describe "examples/" do
  examples = {
    "rspec" => %w[bundle exec rspec],
    "minitest" => %w[bundle exec rake test]
  }

  def run_example(name, command, env = {})
    Dir.mktmpdir("crap-example") do |dir|
      project = File.join(dir, name)
      FileUtils.cp_r(File.join(FixtureRunner::GEM_ROOT, "examples", name), project)
      FileUtils.rm_rf(File.join(project, "coverage"))
      full_env = { "BUNDLE_GEMFILE" => File.join(FixtureRunner::GEM_ROOT, "Gemfile"), "NO_COLOR" => "1" }.merge(env)
      _out, err, status = Open3.capture3(full_env, *command, chdir: project)
      json_path = File.join(project, "coverage", "crap", "crap.json")
      json = File.exist?(json_path) ? JSON.parse(File.read(json_path)) : nil
      yield status, err, json, project
    end
  end

  examples.each do |name, command|
    describe name do
      it "passes and flags the untested customs_fee, as its README says" do
        run_example(name, command) do |status, err, json, project|
          expect(status.exitstatus).to eq(0), err
          scores = json["files"].flat_map { |f| f["methods"] }.to_h { |m| [m["name"], m["score"]] }
          expect(scores).to eq("Shipping#customs_fee" => 56.0, "Shipping#rate" => 10.37,
                               "Shipping#free?" => 1.0, "Shipping#label" => 1.0)
          expect(File.exist?(File.join(project, "coverage", "crap", "index.html"))).to be(true)
          expect(File.exist?(File.join(project, "coverage", "index.html"))).to be(true)
        end
      end

      it "exits 1 with CRAP_FAIL=1" do
        run_example(name, command, "CRAP_FAIL" => "1") do |status, err|
          expect(status.exitstatus).to eq(1)
          expect(err).to include("CRAP thresholds exceeded")
        end
      end
    end
  end
end
