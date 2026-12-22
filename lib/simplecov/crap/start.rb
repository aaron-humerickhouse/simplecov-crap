# frozen_string_literal: true

module SimpleCov
  module Crap
    class << self
      # One-line setup for projects without their own SimpleCov configuration:
      #
      #   SimpleCov::Crap.start(method_threshold: 25) { add_filter "/vendor/" }
      #
      # Options go to SimpleCov::Crap.configuration; the block is evaluated as
      # a SimpleCov.start block. Reports: SimpleCov's HTML plus the CRAP reports.
      def start(profile = nil, **options, &block)
        apply_options(options)
        method_coverage = method_coverage_supported?
        SimpleCov.start(profile) do
          enable_coverage :method if method_coverage
          formatter SimpleCov::Formatter::MultiFormatter.new([
                                                               SimpleCov::Formatter::HTMLFormatter,
                                                               SimpleCov::Formatter::CrapFormatter
                                                             ])
          instance_eval(&block) if block
        end
      end

      # SimpleCov 1.x (Ruby >= 3.3) can collect method coverage; 0.22 can't.
      def method_coverage_supported?
        return false unless defined?(SimpleCov::Configuration::SUPPORTED_COVERAGE_CRITERIA)

        SimpleCov::Configuration::SUPPORTED_COVERAGE_CRITERIA.include?(:method)
      end

      private

      def apply_options(options)
        candidate = configuration.dup
        options.each do |key, value|
          writer = :"#{key}="
          unless Configuration.public_method_defined?(writer)
            raise ArgumentError, "unknown simplecov-crap option: #{key}"
          end

          candidate.public_send(writer, value)
        end
        candidate.validate!
        @configuration = candidate
      end
    end
  end
end
