# frozen_string_literal: true

# Dogfooding: measure this gem with itself. Coverage must start before the
# gem's files load, so the formatter is attached after the require.
require "simplecov"
SimpleCov.start do
  # SimpleCov 1.x renamed add_filter to skip; 0.22 (Ruby < 3.3) only has add_filter.
  if respond_to?(:skip)
    skip("/spec/")
  else
    # 0.22's default root filter caches SimpleCov.root the first time it runs,
    # so once a spec has scored files under a temp root, every later root
    # (including this project's, for the dogfood report) is filtered out.
    # Swap it for one that reads the root each time.
    filters.clear
    add_filter { |src| !src.filename.start_with?("#{SimpleCov.root}#{File::SEPARATOR}") }
    add_filter "/vendor/bundle/"
    add_filter "/spec/"
  end
  enable_coverage :method if SimpleCov::Configuration::SUPPORTED_COVERAGE_CRITERIA.include?(:method)
end

require "simplecov-crap"
require "tmpdir"

SimpleCov.formatter = SimpleCov::Formatter::MultiFormatter.new([
                                                                 SimpleCov::Formatter::HTMLFormatter,
                                                                 SimpleCov::Formatter::CrapFormatter
                                                               ])

Dir[File.join(__dir__, "support", "**", "*.rb")].each { |f| require f }

RSpec.configure do |config|
  config.expect_with :rspec do |c|
    c.syntax = :expect
  end
  config.disable_monkey_patching!
  config.order = :random
  Kernel.srand config.seed
end
