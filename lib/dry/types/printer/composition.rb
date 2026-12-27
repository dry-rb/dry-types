# frozen_string_literal: true

module Dry
  module Types
    # @api private
    class Printer
      # @api private
      class Composition
        def initialize(printer)
          @printer = printer
          freeze
        end

        def visit(composition)
          visit_constructors(composition) do |constructors|
            @printer.visit_options(composition.options, composition.meta) do |opts|
              yield "#{composition.class.composition_name}<#{constructors}#{opts}>"
            end
          end
        end

        private

        def visit_constructors(composition)
          visit_constructor(composition.left, composition.class, left: true) do |left|
            visit_constructor(composition.right, composition.class) do |right|
              yield "#{left} #{composition.class.operator} #{right}"
            end
          end
        end

        def visit_constructor(type, parent, left: false, &)
          # Implication is right-associative in the compact representation.
          return @printer.visit(type, &) if left && type.is_a?(Implication)

          if type.is_a?(parent) && type.options.empty? && type.meta.empty?
            visit_constructors(type, &)
          else
            @printer.visit(type, &)
          end
        end
      end
    end
  end
end
