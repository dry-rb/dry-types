# frozen_string_literal: true

require "dry/core/equalizer"
require "dry/types/options"
require "dry/types/meta"

module Dry
  module Types
    # An intersection applies both types to the same input, stopping at the
    # first failure. Both types must accept the input.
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
      def call_safe(input)
        lhs = left.call_safe(input) { |*output| return yield(*output) }
        rhs = right.call_safe(input) { |*output| return yield(*output) }

        merge_results(lhs, rhs)
      end

      # @param [Object] input
      # @yieldparam [Result::Failure] failure the first failed attempt
      # @return [Result] the merged success or the first failure
      # @return [Object] the block result on failure if a block is given
      #
      # @api public
      def try(input)
        outputs = [left, right].map do |side|
          result = side.try(input)
          return block_given? ? yield(result) : result if result.failure?

          result.input
        end

        Result::Success.new(merge_results(*outputs))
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
