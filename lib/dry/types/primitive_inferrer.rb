# frozen_string_literal: true

module Dry
  module Types
    # PrimitiveInferrer returns the list of classes matching a type.
    #
    # @api public
    class PrimitiveInferrer
      extend Core::Cache

      # Compiler reduces type AST into a list of primitives
      #
      # @api private
      class Compiler
        # @api private
        def visit(node)
          meth, rest = node
          public_send(:"visit_#{meth}", rest)
        end

        # @api private
        def visit_nominal(node) = node[0]

        # @api private
        def visit_hash(_) = ::Hash
        alias_method :visit_schema, :visit_hash
        alias_method :visit_map, :visit_hash

        # @api private
        def visit_array(_) = ::Array

        # @api private
        def visit_lax(node) = visit(node)

        # @api private
        def visit_constructor(node) = visit(node[0])

        # @api private
        def visit_enum(node) = visit(node[0])

        # @api private
        def visit_sum(node)
          left, right = node

          [visit(left), visit(right)].flatten(1)
        end

        # @api private
        def visit_intersection(node)
          left, right = node
          lhs, rhs = Array(visit(left)), Array(visit(right))

          lhs.flat_map { |a| rhs.filter_map { |b| common_primitive(a, b) } }.uniq
        end

        # A failed condition passes the original value through unchanged.
        #
        # @api private
        def visit_implication(node)
          left, right = node
          left.first == :any ? visit(right) : ::Object
        end

        # @api private
        def visit_constrained(node) = visit(node[0])

        # @api private
        def visit_any(_) = ::Object

        private

        def common_primitive(lhs, rhs)
          return lhs if rhs == ::Object || lhs <= rhs
          return rhs if lhs == ::Object || rhs <= lhs

          # Only unrelated classes are disjoint. A subclass can mix in modules.
          ::Object unless lhs.is_a?(::Class) && rhs.is_a?(::Class)
        end
      end

      # @return [Compiler]
      # @api private
      attr_reader :compiler

      # @api private
      def initialize
        @compiler = Compiler.new
      end

      # Infer primitives from the provided type
      #
      # @return [Array[Class]]
      #
      # @api private
      def [](type)
        self.class.fetch_or_store(type) do
          Array(compiler.visit(type.to_ast)).freeze
        end
      end
    end
  end
end
