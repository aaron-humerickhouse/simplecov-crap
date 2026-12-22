# frozen_string_literal: true

module SimpleCov
  module Crap
    # Threshold comparisons. A nil threshold turns the check off.
    #
    # Methods are crappy at or above their threshold; files and CRAP % only
    # fail when they go above theirs.
    module Thresholds
      module_function

      def method_violation?(score, threshold)
        !threshold.nil? && score >= threshold
      end

      def file_violation?(score, threshold)
        !threshold.nil? && score > threshold
      end

      def crap_percent_violation?(percent, threshold)
        !threshold.nil? && percent > threshold
      end
    end
  end
end
