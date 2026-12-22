# frozen_string_literal: true

require "open3"
require "json"
require "tmpdir"
require "fileutils"

# Runs a fixture project's test suite in a subprocess against this gem.
module FixtureRunner
  GEM_ROOT = File.expand_path("../..", __dir__)
  FIXTURES = File.join(GEM_ROOT, "spec", "fixtures")

  COMMANDS = {
    "rspec_project" => %w[bundle exec rspec],
    "minitest_project" => %w[bundle exec ruby -Itest -Ilib test/calc_test.rb],
    "start_project" => %w[bundle exec rspec]
  }.freeze

  Run = Struct.new(:stdout, :stderr, :status, :json, :project_dir, keyword_init: true) do
    def method(name)
      json["files"].flat_map { |f| f["methods"] }.find { |m| m["name"] == name }
    end
  end

  module_function

  def run(project, env = {})
    workdir = Dir.mktmpdir("crap-fixture")
    project_dir = File.join(workdir, project)
    FileUtils.cp_r(File.join(FIXTURES, project), project_dir)
    out_dir = File.join(workdir, "crap-out")
    full_env = { "BUNDLE_GEMFILE" => File.join(GEM_ROOT, "Gemfile"), "CRAP_OUT" => out_dir,
                 "NO_COLOR" => "1" }.merge(env)
    stdout, stderr, status = Open3.capture3(full_env, *COMMANDS.fetch(project), chdir: project_dir)
    json_path = File.join(out_dir, "crap.json")
    json = File.exist?(json_path) ? JSON.parse(File.read(json_path)) : nil
    Run.new(stdout: stdout, stderr: stderr, status: status, json: json, project_dir: project_dir)
  end
end
