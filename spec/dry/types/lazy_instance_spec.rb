# frozen_string_literal: true

RSpec.describe Dry::Types::LazyInstance do
  let(:mod) { Dry::Types() }

  subject(:type) { mod.Strict("Test::LazyTarget") }

  let(:target) { Class.new }

  before do
    stub_const("Test::LazyTarget", target)
  end

  describe "late binding" do
    it "does not resolve the constant when the type is built" do
      expect(Object).not_to receive(:const_get)

      mod.Strict("Test::NotLoadedYet")
    end

    it "does not resolve the constant when composing the type" do
      expect(Object).not_to receive(:const_get)

      lazy = mod.Strict("Test::NotLoadedYet")

      lazy.optional
      lazy.default { nil }
      lazy.constrained(min_size: 1)
      lazy.meta(foo: :bar)
      lazy.lax
      lazy.name
      lazy.to_s
      lazy.constrained?
      lazy.default?
      lazy.optional?
    end

    it "resolves the constant once, on first use" do
      expect(Object).to receive(:const_get).with("Test::LazyTarget").once.and_call_original

      type[target.new]
      type[target.new]
    end

    it "picks up a constant defined after the type was built" do
      lazy = mod.Strict("Test::DefinedLater")
      klass = Class.new
      stub_const("Test::DefinedLater", klass)

      expect(lazy.valid?(klass.new)).to be(true)
    end

    it "strips a leading ::" do
      expect(mod.Strict("::Test::LazyTarget").name).to eql("Test::LazyTarget")
      expect(mod.Strict("::Test::LazyTarget").primitive).to be(target)
    end
  end

  describe "#call" do
    it "returns instances of the class" do
      value = target.new

      expect(type[value]).to be(value)
    end

    it "accepts subclass instances" do
      value = Class.new(target).new

      expect(type[value]).to be(value)
    end

    it "raises on other values" do
      expect { type[Object.new] }.to raise_error(Dry::Types::ConstraintError)
    end

    it "calls the block on failure when one is given" do
      expect(type.(1) { :fallback }).to be(:fallback)
    end

    it "raises NameError when the constant is missing" do
      expect { mod.Strict("Test::Missing")[1] }.to raise_error(NameError, /Test::Missing/)
    end

    it "raises ArgumentError when the constant is not a class or module" do
      stub_const("Test::NotAClass", 1)

      expect { mod.Strict("Test::NotAClass")[1] }.to raise_error(
        ArgumentError, "Expected Test::NotAClass to reference a class or module, got 1"
      )
    end
  end

  describe "#try" do
    it "returns a success for instances" do
      expect(type.try(target.new)).to be_success
    end

    it "returns a failure for other values" do
      expect(type.try(1)).to be_failure
    end
  end

  describe "#valid?" do
    it "checks instances" do
      expect(type.valid?(target.new)).to be(true)
      expect(type.valid?(1)).to be(false)
      expect(type === target.new).to be(true)
    end
  end

  describe "#primitive" do
    it "returns the resolved class" do
      expect(type.primitive).to be(target)
      expect(type.primitive?(target.new)).to be(true)
    end
  end

  describe "composition" do
    it "works with optional" do
      optional = type.optional

      expect(optional).to be_optional
      expect(optional[nil]).to be_nil
      expect(optional[target.new]).to be_a(target)
      expect { optional[1] }.to raise_error(Dry::Types::ConstraintError)
    end

    it "works in sums with constrained types" do
      sum = Dry::Types["strict.integer"] | type

      expect(sum).to be_constrained
      expect(sum[1]).to be(1)
      expect(sum[target.new]).to be_a(target)
      expect(sum.rule.("foo")).to be_failure
    end

    it "works with default" do
      value = target.new.freeze

      expect(type.default(value).call).to be(value)
    end

    it "works with lax" do
      expect(type.lax[1]).to be(1)
    end

    it "works with additional constraints" do
      stub_const("Test::LazyString", String)
      constrained = mod.Strict("Test::LazyString").constrained(min_size: 2)

      expect(constrained["ab"]).to eql("ab")
      expect { constrained["a"] }.to raise_error(Dry::Types::ConstraintError)
      expect { constrained[1] }.to raise_error(Dry::Types::ConstraintError)
    end
  end

  describe "#to_ast" do
    it "matches the eager instance type" do
      expect(type.to_ast).to eql(mod.Strict(target).to_ast)
    end

    it "includes meta" do
      expect(type.meta(foo: :bar).to_ast).to eql(mod.Strict(target).meta(foo: :bar).to_ast)
    end
  end

  describe "#meta" do
    it "keeps the type lazy" do
      with_meta = type.meta(foo: :bar)

      expect(with_meta).to be_a(described_class)
      expect(with_meta.meta).to eql(foo: :bar)
      expect(with_meta.name).to eql("Test::LazyTarget")
    end
  end

  describe "equality" do
    it "is equal to a type with the same name" do
      expect(type).to eql(mod.Strict("Test::LazyTarget"))
      expect(type.hash).to eql(mod.Strict("Test::LazyTarget").hash)
    end

    it "is not equal to a type with a different name" do
      expect(type).not_to eql(mod.Strict("Test::Other"))
    end
  end

  describe "#to_s" do
    it "prints the name without resolving it" do
      expect(mod.Strict("Test::Missing").to_s).to eql(
        "#<Dry::Types[LazyInstance<Test::Missing>]>"
      )
      expect(mod.Strict("Test::Missing").meta(foo: :bar).to_s).to eql(
        "#<Dry::Types[LazyInstance<Test::Missing meta={foo: :bar}>]>"
      )
    end
  end

  describe "with dry-struct" do
    it "does not load the referenced class when the attribute is declared" do
      require "dry/struct"

      expect(Object).not_to receive(:const_get)

      lazy = mod.Strict("Test::NotLoadedYet")

      Class.new(Dry::Struct) do
        attribute :target, lazy
        attribute? :maybe_target, lazy.optional
      end
    end

    it "checks the attribute on instantiation" do
      require "dry/struct"

      lazy = type

      struct = Class.new(Dry::Struct) do
        attribute :target, lazy
      end

      value = target.new

      expect(struct.new(target: value).target).to be(value)
      expect { struct.new(target: 1) }.to raise_error(Dry::Struct::Error)
    end
  end
end
