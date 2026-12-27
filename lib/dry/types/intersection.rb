# frozen_string_literal: true

require "dry/core/equalizer"
require "dry/types/options"
require "dry/types/meta"

module Dry
  module Types
    # An intersection applies both types to the same input.
    # Both types must accept the input.
    #
    # Successful hashes merge recursively, with the right value taking
    # precedence on conflicting fields. Arrays of equal length combine
    # element by element. Other results keep the left value at the top level.
    #
    # @example
    #   types = Dry.Types
    #   id = types.Hash(user: types.Hash(id: types::Params::Integer))
    #   name = types.Hash(user: types.Hash(name: types::String))
    #   (id & name)[user: {id: "1", name: "Sam"}]
    #   # => {user: {id: 1, name: "Sam"}}
    #
    # @api public
    class Intersection
      include Composition

      def self.operator = :&

      # @param [Object] input
      #
      # @return [Object]
      #
      # @api private
      def call_unsafe(input)
        merge_results(left.call_unsafe(input), right.call_unsafe(input))
      end

      # @param [Object] input
      #
      # @return [Object]
      #
      # @api private
      def call_safe(input, &) = try_sides(input, &).input

      # @param [Object] input
      #
      # @api public
      def try(input)
        try_sides(input) do |failure|
          if block_given?
            yield(failure)
          else
            failure
          end
        end
      end

      # @param [Object] value
      #
      # @return [Boolean]
      #
      # @api private
      def primitive?(value)
        left.primitive?(value) && right.primitive?(value)
      end

      private

      # @api private
      def try_sides(input, &block)
        results = []

        [left, right].each do |side|
          result = try_side(side, input, &block)
          return result if result.failure?

          results << result
        end

        Result::Success.new(merge_results(*results.map(&:input)))
      end

      # @api private
      def try_side(side, input)
        failure = nil

        result = side.try(input) do |f|
          failure = f
          yield(f)
        end

        if result.is_a?(Result)
          result
        elsif failure
          Result::Failure.new(result, failure)
        else
          Result::Success.new(result)
        end
      end

      # Keep the left result unless two schemas supply the same key, where
      # Hash#merge gives the right value precedence. Only pair aligned arrays.
      #
      # @api private
      def merge_results(lhs, rhs, prefer_right: false)
        return lhs if lhs.equal?(rhs)

        case [lhs, rhs]
        in [::Hash, ::Hash]
          lhs.merge(rhs) { |_, l, r| merge_results(l, r, prefer_right: true) }
        in [::Array, ::Array] if lhs.size == rhs.size
          lhs.zip(rhs).map { merge_results(_1, _2, prefer_right: prefer_right) }
        else
          prefer_right ? rhs : lhs
        end
      end
    end
  end
end
