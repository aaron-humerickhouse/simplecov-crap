# frozen_string_literal: true

# Dogfooding: measure this gem with itself. Coverage must start before the
# gem's files load, so the formatter is attached after the require.
require "simplecov"
SimpleCov.start do
  # SimpleCov 1.x renamed add_filter to skip; 0.22 (Ruby < 3.3) only has add_filter.
  respond_to?(:skip) ? skip("/spec/") : add_filter("/spec/")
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
