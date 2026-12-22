# frozen_string_literal: true

require_relative "lib/simplecov/crap/version"

Gem::Specification.new do |spec|
  spec.name = "simplecov-crap"
  spec.version = SimpleCov::Crap::VERSION
  spec.authors = ["Aaron Humerickhouse"]
  spec.summary = "CRAP (Change Risk Anti-Patterns) scores from SimpleCov coverage, for RSpec and Minitest"
  spec.description = <<~DESC
    Scores every method's CRAP (cyclomatic complexity combined with test coverage) using
    SimpleCov data, writes CLI, JSON and self-contained HTML reports, and can optionally
    fail CI when methods, files or the share of risky methods cross a threshold.
  DESC
  spec.license = "MIT"
  spec.homepage = "https://github.com/aaron-humerickhouse/simplecov-crap"
  spec.required_ruby_version = ">= 3.0"

  spec.files = Dir["lib/**/*", "exe/*", "README.md", "LICENSE.txt", "CHANGELOG.md"]
  spec.bindir = "exe"
  spec.executables = ["simplecov-crap"]
  spec.require_paths = ["lib"]

  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "#{spec.homepage}/issues"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.add_dependency "prism", ">= 1.0", "< 3"
  spec.add_dependency "simplecov", ">= 0.22", "< 2"
end
