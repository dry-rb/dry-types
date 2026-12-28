# frozen_string_literal: true

module Dry
  module Types
    # Common coercion functions used by the built-in `Params` and `JSON` types
    #
    # @api public
    module Coercions
      include Dry::Core::Constants

      # @param [#to_str, Object] input
      #
      # @return [Date, Object]
      #
      # @see Date.parse
      #
      # @api public
      def to_date(input, &)
        if input.respond_to?(:to_str)
          begin
            ::Date.parse(input)
          rescue ::ArgumentError, ::RangeError => exception
            CoercionError.handle(exception, &)
          end
        elsif input.is_a?(::Date)
          input
        elsif block_given?
          yield
        else
          raise CoercionError, "#{input.inspect} is not a string"
        end
      end

      # @param [#to_str, Object] input
      #
      # @return [DateTime, Object]
      #
      # @see DateTime.parse
      #
      # @api public
      def to_date_time(input, &)
        if input.respond_to?(:to_str)
          begin
            ::DateTime.parse(input)
          rescue ::ArgumentError => exception
            CoercionError.handle(exception, &)
          end
        elsif input.is_a?(::DateTime)
          input
        elsif block_given?
          yield
        else
          raise CoercionError, "#{input.inspect} is not a string"
        end
      end

      # @param [#to_str, Object] input
      #
      # @return [Time, Object]
      #
      # @see Time.parse
      #
      # @api public
      def to_time(input, &)
        if input.respond_to?(:to_str)
          begin
            ::Time.parse(input).tap { raise ::ArgumentError, "invalid date" if nonexistent_calendar_date?(input) }
          rescue ::ArgumentError => exception
            CoercionError.handle(exception, &)
          end
        elsif input.is_a?(::Time)
          input
        elsif block_given?
          yield
        else
          raise CoercionError, "#{input.inspect} is not a string"
        end
      end

      # @param [#to_sym, Object] input
      #
      # @return [Symbol, Object]
      #
      # @raise CoercionError
      #
      # @api public
      def to_symbol(input, &)
        input.to_sym
      rescue ::NoMethodError => exception
        CoercionError.handle(exception, &)
      end

      private

      # Time.parse rolls a day that the month does not have over into the next
      # month, so "2026-02-30" becomes March 2, while Date.parse and
      # DateTime.parse raise ArgumentError for the same string. Detect such a
      # date from the calendar fields read out of the string. A date given
      # without a year is checked against the current year, which Time.parse
      # fills in.
      #
      # @param [#to_str] input
      #
      # @return [Boolean]
      #
      # @api private
      def nonexistent_calendar_date?(input)
        date = ::Date._parse(input.to_str)
        mon = date[:mon]
        mday = date[:mday]
        return false unless mon && mday

        !::Date.valid_date?(date[:year] || ::Date.today.year, mon, mday)
      rescue ::ArgumentError
        false
      end

      # Checks whether String is empty
      #
      # @param [String, Object] value
      #
      # @return [Boolean]
      #
      # @api private
      def empty_str?(value) = EMPTY_STRING.eql?(value)
    end
  end
end
