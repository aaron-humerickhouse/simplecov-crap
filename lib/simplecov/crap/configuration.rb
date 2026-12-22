# frozen_string_literal: true

module SimpleCov
  module Crap
    # Settings for scoring, thresholds and report output.
    class Configuration
      FORMATS = %i[cli html json].freeze
      FILE_SCORES = %i[sum average max].freeze

      attr_accessor :method_threshold, :file_threshold, :crap_percent_threshold,
                    :fail_on_threshold, :output_dir, :cli_limit
      attr_reader :formats, :file_score

      def initialize
        @formats = FORMATS.dup
        @method_threshold = 30
        @file_threshold = nil
        @file_score = :sum
        @crap_percent_threshold = nil
        @fail_on_threshold = false
        @output_dir = nil
        @cli_limit = 20
      end

      def formats=(value)
        @formats = Array(value).map { |f| f.to_s.strip.to_sym }
      end

      def file_score=(value)
        @file_score = value.to_s.strip.to_sym
      end

      def validate!
        validate_choices!
        check_threshold!(:method_threshold, method_threshold, allow_nil: false)
        check_threshold!(:file_threshold, file_threshold, allow_nil: true)
        check_threshold!(:crap_percent_threshold, crap_percent_threshold, allow_nil: true)
        unless cli_limit.is_a?(Integer) && cli_limit.positive?
          raise ArgumentError, "cli_limit must be a positive Integer, got #{cli_limit.inspect}"
        end
        unless [true, false].include?(fail_on_threshold)
          raise ArgumentError, "fail_on_threshold must be true or false, got #{fail_on_threshold.inspect}"
        end

        self
      end

      def resolved_output_dir
        output_dir || File.join(SimpleCov.coverage_path, "crap")
      end

      private

      def validate_choices!
        unknown = formats - FORMATS
        raise ArgumentError, "unknown format(s): #{unknown.join(', ')} (expected #{FORMATS.join(', ')})" if unknown.any?
        return if FILE_SCORES.include?(file_score)

        raise ArgumentError, "file_score must be one of #{FILE_SCORES.join(', ')}, got #{file_score.inspect}"
      end

      def check_threshold!(name, value, allow_nil:)
        return if value.nil? && allow_nil
        return if value.is_a?(Numeric) && !value.negative?

        raise ArgumentError, "#{name} must be a non-negative number#{' or nil' if allow_nil}, got #{value.inspect}"
      end
    end

    class << self
      def configuration
        @configuration ||= Configuration.new
      end

      # Validates on return, so a bad value fails at setup time instead of
      # inside the formatter (where SimpleCov only prints a warning).
      def configure
        yield configuration
        configuration.validate!
      end

      def reset_configuration!
        @configuration = Configuration.new
      end
    end
  end
end
