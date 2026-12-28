# frozen_string_literal: true

module Dry
  module Types
    # Instance type that references its class by name and resolves it lazily
    #
    # Building the type does not load the referenced constant. The constant is
    # looked up (and thus autoloaded, if applicable) the first time the type is
    # used to check or coerce a value, or when its AST is requested.
    #
    # @example
    #   Types::User = Types.Instance("User")
    #   Types::User[User.new] # User is resolved here
    #
    # @api public
    class LazyInstance
      include Type
      include Options
      include Meta
      include Builder
      include Printable
      include ::Dry::Equalizer(:name, :options, :meta, inspect: false, immutable: true)

      # @return [String] name of the referenced class or module
      attr_reader :name

      # @param [String] name
      # @param [Hash] options
      #
      # @api private
      def initialize(name, **options)
        super
        @name = name.to_s.delete_prefix("::").freeze
        @resolved = {}
        freeze
      end

      # Referenced class or module, resolved on first call
      #
      # @raise [NameError] if the constant is not defined
      # @raise [ArgumentError] if the constant is not a class or module
      #
      # @return [Class, Module]
      #
      # @api public
      def primitive = type.primitive

      # The underlying constrained instance type, built on first call
      #
      # @return [Constrained]
      #
      # @api public
      def type
        @resolved.fetch(:type) { @resolved[:type] = build_type }
      end

      # @return [false]
      #
      # @api public
      def default? = false

      # @return [true]
      #
      # @api public
      def constrained? = true

      # @return [false]
      #
      # @api public
      def optional? = false

      # @api private
      def call_unsafe(input) = type.call_unsafe(input)

      # @api private
      def call_safe(input, &) = type.call_safe(input, &)

      # @see Nominal#try
      #
      # @api public
      def try(input, &) = type.try(input, &)

      # @api public
      def success(input) = type.success(input)

      # @api public
      def failure(input, error) = type.failure(input, error)

      # @param [Object] value
      #
      # @return [Boolean]
      #
      # @api public
      def primitive?(value) = type.primitive?(value)

      # @return [Dry::Logic::Rule]
      #
      # @api public
      def rule = type.rule

      # @see Nominal#to_ast
      #
      # @api public
      def to_ast(meta: true) = type.to_ast(meta: meta)

      # @api public
      def to_proc = proc { |value| self.(value) }

      private

      # @api private
      def build_type
        klass = ::Object.const_get(name)

        unless klass.is_a?(::Module)
          raise ::ArgumentError, "Expected #{name} to reference a class or module, got #{klass.inspect}"
        end

        nominal =
          if klass <= ::Array
            Array.new(klass)
          elsif klass <= ::Hash
            Hash.new(klass)
          else
            Nominal.new(klass)
          end

        nominal.constrained(type: klass).meta(meta)
      end
    end
  end
end
