# frozen_string_literal: true

module SimpleCov
  module Crap
    # The CRAP formula and the CRAP load estimate.
    module Score
      module_function

      # comp² × (1 − cov)³ + comp
      def crap(complexity, coverage)
        ((complexity**2) * ((1.0 - coverage)**3)) + complexity
      end

      # Rough count of tests (uncovered complexity) plus extract-method
      # refactors (complexity / threshold) needed to bring a crappy method
      # under the threshold. Zero for methods that aren't crappy.
      def crap_load(complexity, coverage, threshold)
        return 0.0 unless Thresholds.method_violation?(crap(complexity, coverage), threshold)

        (complexity * (1.0 - coverage)) + (complexity.to_f / threshold)
      end
    end
  end
end
