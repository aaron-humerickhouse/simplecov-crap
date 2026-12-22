# frozen_string_literal: true

require "prism"

module SimpleCov
  module Crap
    # Cyclomatic complexity of one method: 1 plus one for every decision point.
    #
    # Decision points: if/elsif/ternary, unless, while, until, for, each `when`,
    # each pattern-matching `in`, each `rescue` clause, rescue modifiers,
    # `&&`/`and`, `||`/`or`, and every `||=` / `&&=` style assignment.
    # Blocks and lambdas count toward the enclosing method; nested `def`s don't.
    class ComplexityCounter < Prism::Visitor
      DECISION_NODES = %i[
        if_node unless_node while_node until_node for_node when_node in_node
        rescue_node rescue_modifier_node and_node or_node
      ].freeze

      OPERATOR_WRITE_NODES = Prism::Visitor.instance_methods.grep(/\Avisit_\w+_(or|and)_write_node\z/)
                                           .map { |name| name.to_s.delete_prefix("visit_").to_sym }
                                           .freeze

      def self.count(def_node)
        counter = new
        [def_node.parameters, def_node.body].compact.each { |node| node.accept(counter) }
        counter.count
      end

      attr_reader :count

      def initialize
        super
        @count = 1
      end

      (DECISION_NODES + OPERATOR_WRITE_NODES).each do |type|
        define_method(:"visit_#{type}") do |node|
          @count += 1
          super(node)
        end
      end

      # Nested method definitions are scored separately.
      def visit_def_node(_node); end
    end
  end
end
