# frozen_string_literal: true

require "prism"

module SimpleCov
  module Crap
    # Finds every method definition in a Ruby source string.
    class MethodExtractor < Prism::Visitor
      def self.extract(source:, path:)
        result = Prism.parse(source, filepath: path)
        if result.errors.any?
          first = result.errors.first
          raise ParseError, "#{path}:#{first.location.start_line}: #{first.message}"
        end

        extractor = new
        result.value.accept(extractor)
        extractor.records
      end

      attr_reader :records

      def initialize
        super
        @records = []
        @namespace = []
        @singleton = []
        @defs = []
      end

      def visit_module_node(node)
        within_namespace(node.constant_path.slice) { super }
      end

      def visit_class_node(node)
        within_namespace(node.constant_path.slice) { super }
      end

      # `Point = Struct.new(:x) do ... end`, `Thing = Class.new { ... }`,
      # `Value = Data.define(:a) do ... end`: methods in the block belong to
      # the constant being assigned.
      def visit_constant_write_node(node)
        value = node.value
        return super unless value.is_a?(Prism::CallNode) && value.block.is_a?(Prism::BlockNode)

        within_namespace(node.name.to_s) { super }
      end

      def visit_singleton_class_node(node)
        label = node.expression.is_a?(Prism::SelfNode) ? namespace_name : node.expression.slice
        @singleton.push(label)
        super
      ensure
        @singleton.pop
      end

      def visit_def_node(node)
        record = build_record(node)
        @defs.last&.excluded_ranges&.push(record.start_line..record.end_line)
        @records << record
        @defs.push(record)
        begin
          super
        ensure
          @defs.pop
        end
      end

      private

      def within_namespace(name)
        @namespace.push(name)
        yield
      ensure
        @namespace.pop
      end

      def namespace_name
        @namespace.empty? ? "Object" : @namespace.join("::")
      end

      def build_record(node)
        MethodRecord.new(
          name: method_name(node),
          start_line: node.location.start_line,
          end_line: node.location.end_line,
          complexity: ComplexityCounter.count(node),
          endless: !node.equal_loc.nil?,
          excluded_ranges: []
        )
      end

      def method_name(node)
        receiver = node.receiver
        if receiver.nil?
          @singleton.last ? "#{@singleton.last}.#{node.name}" : "#{namespace_name}##{node.name}"
        elsif receiver.is_a?(Prism::SelfNode)
          "#{namespace_name}.#{node.name}"
        else
          "#{receiver.slice}.#{node.name}"
        end
      end
    end
  end
end
