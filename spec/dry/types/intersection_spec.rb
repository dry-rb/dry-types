# frozen_string_literal: true

RSpec.describe Dry::Types::Intersection do
  let(:t) { Dry.Types }

  let(:callable_type) { t.Interface(:call) }
  let(:procable_type) { t.Interface(:to_proc) }
  let(:function_type) { callable_type & procable_type }

  describe "common nominal behavior" do
    subject(:type) { function_type }

    it_behaves_like "Dry::Types::Nominal#meta"
    it_behaves_like "Dry::Types::Nominal without primitive"
    it_behaves_like "a composable constructor"

    it "is frozen" do
      expect(type).to be_frozen
    end
  end

  it_behaves_like "a constrained type" do
    let(:type) { function_type }

    it_behaves_like "a composable constructor"
  end

  describe "#[]" do
    it "works with two pass-through types" do
      type = t::Nominal::Hash & t.Hash(foo: t::Nominal::Integer)

      expect(type[{foo: ""}]).to eql({foo: ""})
      expect(type[{foo: 312}]).to eql({foo: 312})
    end

    it "works with two strict types" do
      type = t::Strict::Hash & t.Hash(foo: t::Strict::Integer)

      expect(type[{foo: 312}]).to eql({foo: 312})

      expect { type[312] }.to raise_error(Dry::Types::CoercionError)
    end

    it "is aliased as #call" do
      type = t::Nominal::Hash & t.Hash(foo: t::Nominal::Integer)

      expect(type.call({foo: ""})).to eql({foo: ""})
      expect(type.call({foo: 312})).to eql({foo: 312})
    end

    it "works with two constructor & constrained types" do
      left = t.Array(t::Strict::Hash)
      right = t.Array(t.Hash(foo: t::Nominal::Integer))

      type = left & right

      expect(type[[{foo: 312}]]).to eql([{foo: 312}])
    end

    it "works with two complex types with constraints" do
      type =
        t
          .Array(t.Array(t::Coercible::String.constrained(min_size: 5)).constrained(size: 2))
          .constrained(min_size: 1) &
        t
          .Array(t.Array(t::Coercible::String.constrained(format: /foo/)).constrained(size: 2))
          .constrained(min_size: 2)

      expect(type.([%w[foofoo barfoo], %w[bazfoo fooqux]])).to eql(
        [%w[foofoo barfoo], %w[bazfoo fooqux]]
      )

      expect { type[:oops] }.to raise_error(Dry::Types::ConstraintError, /:oops/)

      expect { type[[]] }.to raise_error(Dry::Types::ConstraintError, /\[\]/)

      expect { type.([%i[foo]]) }.to raise_error(Dry::Types::ConstraintError, /\[:foo\]/)

      expect { type.([[1], [2]]) }.to raise_error(Dry::Types::ConstraintError, /2, \[1\]/)

      expect { type.([%w[foofoo barfoo], %w[bazfoo foo]]) }.to raise_error(
        Dry::Types::ConstraintError,
        /min_size\?\(5, "foo"\)/
      )
    end
  end

  describe "merging successful results" do
    it "keeps fields and coercions from both sides of nested schemas" do
      left = t.Hash(user: t.Hash(id: t::Params::Integer))
      right = t.Hash(user: t.Hash(active: t::Params::Bool))
      type = left & right
      input = {user: {id: "1", active: "true"}.freeze}.freeze
      output = {user: {id: 1, active: true}}

      expect(type[input]).to eql(output)
      expect(type.call(input) { :failed }).to eql(output)
      expect(type.try(input).input).to eql(output)
      expect((right & left)[input]).to eql(output)
    end

    it "combines the corresponding records in arrays nested under a hash key" do
      left = t.Hash(users: t.Array(t.Hash(id: t::Params::Integer)))
      right = t.Hash(users: t.Array(t.Hash(name: t::String)))
      input = {users: [{id: "1", name: "A"}, {id: "2", name: "B"}]}

      expect((left & right)[input]).to eql(users: [{id: 1, name: "A"}, {id: 2, name: "B"}])
    end

    it "keeps the right-hand value for conflicting hash fields" do
      left = t.Hash(id: t::Params::Integer, ids: t.Array(t::Params::Integer))
      right = t.Hash(id: t::Coercible::Float, ids: t.Array(t::Coercible::Float))

      expect((left & right)[id: "12", ids: ["1"]]).to eql(id: 12.0, ids: [1.0])
    end

    it "uses the left result when only one side returns a collection" do
      expect((t::Hash & t::Coercible::String)[{id: 1}]).to eql(id: 1)
      expect((t::Array & t::Coercible::String).try([1, 2]).input).to eql([1, 2])
    end

    it "does not attach IDs to the wrong records when the left result is shorter" do
      names = t.Array(t.Hash(name: t::String)).constructor { |rows| rows.drop(1) }
      ids = t.Array(t.Hash(id: t::Integer))
      rows = [{id: 1, name: "A"}, {id: 2, name: "B"}, {id: 3, name: "C"}]

      expect((names & ids)[rows]).to eql([{name: "B"}, {name: "C"}])
    end

    it "does not combine unrelated array members when a constructor removes an element" do
      type = t::Array & t::Array.constructor(&:compact)
      input = [nil, {id: 1}, {id: 2}]

      expect(type[input]).to eql(input)
    end
  end

  describe "#call with a block" do
    it "does not accept invalid input when a branch has a default" do
      type = t::Integer.default(1) & t::Any

      expect(type.valid?("invalid")).to be(false)
      expect(type.call("invalid") { :failed }).to be(:failed)
    end

    it "yields the partially coerced value from the failing branch" do
      type = t::Any & t::Coercible::Integer.constrained(gt: 0)

      expect(type.call("-1") { |value| [value] }).to eql([-1])
    end

    it "returns the block result unchanged, even when it is a Result" do
      fallback = Dry::Types::Result::Success.new(:fallback)
      type = t::Integer & t::String

      expect(type.call(1) { fallback }).to be(fallback)
    end

    it "respects a lax operand's safe coercion" do
      type = t::Coercible::Integer.lax & t::String

      expect(type.call("invalid") { :failed }).to eql("invalid")
    end
  end

  describe "#try" do
    subject(:type) { function_type }

    it "returns success when value passed" do
      expect(type.try(-> {})).to be_success
    end

    it "returns failure when value did not pass" do
      expect(type.try(:foo)).to be_failure
    end

    it "returns the block value when the right branch fails" do
      type = t::Integer & t::Integer.constrained(gt: 0)

      expect(type.try(-1) { |failure| failure.input }).to eql(-1)
    end

    it "stops at the first failure even when the block returns a success" do
      right = t::Any.constructor { raise "unexpected right branch" }
      fallback = Dry::Types::Result::Success.new(:fallback)
      type = t::Integer & right

      expect(type.try("invalid") { fallback }).to be(fallback)
    end

    it "does not retry the next alternative of a sum" do
      calls = 0
      alternative = t::String.constructor do |value|
        calls += 1
        value
      end
      type = (t::Integer & t::Integer) | alternative

      expect(type.try("fallback").input).to eql("fallback")
      expect(calls).to eq(1)
    end
  end

  describe "#success" do
    subject(:type) { function_type }

    it "returns success when value passed" do
      expect(type.success(-> {})).to be_success
    end

    it "raises ArgumentError when non of the types have a valid input" do
      expect { type.success("foo") }.to raise_error(ArgumentError, /Invalid success value 'foo' /)
    end
  end

  describe "#failure" do
    subject(:type) { Dry::Types["integer"] & Dry::Types["string"] }

    it "returns failure when invalid value is passed" do
      expect(type.failure(true)).to be_failure
    end
  end

  describe "#===" do
    subject(:type) { function_type }

    it "returns boolean" do
      expect(type.===(-> {})).to eql(true)
      expect(type.nil?).to eql(false)
    end

    context "in case statement" do
      let(:value) do
        case -> {}
        when type
          "accepted"
        else
          "invalid"
        end
      end

      it "returns correct value" do
        expect(value).to eql("accepted")
      end
    end
  end

  describe "#default" do
    it "returns a default value intersection type" do
      type = (t::Nominal::Nil & t::Nominal::Nil).default("foo")

      expect(type.call).to eql("foo")
    end
  end

  describe "#constructor" do
    let(:type) do
      (t::Nominal::String & t::Nominal::Nil).constructor do |input|
        input ? "#{input} world" : input
      end
    end

    it "returns the correct value" do
      expect(type.call("hello")).to eql("hello world")
      expect(type.call(nil)).to eql(nil)
      expect(type.call(10)).to eql("10 world")
    end

    it "returns if value is valid" do
      expect(type.valid?("hello")).to eql(true)
      expect(type.valid?(nil)).to eql(true)
      expect(type.valid?(10)).to eql(true)
    end
  end

  describe "#rule" do
    let(:type) { function_type }

    it "returns a rule" do
      rule = type.rule

      expect(rule.(-> {})).to be_success
      expect(rule.(nil)).to be_failure
    end
  end

  describe "#to_s" do
    context "shallow intersection" do
      let(:type) { t::Nominal::String & t::Nominal::Integer }

      it "returns string representation of the type" do
        expect(type.to_s).to eql("#<Dry::Types[Intersection<Nominal<String> & Nominal<Integer>>]>")
      end
    end

    context "constrained" do
      let(:type) { t::Nominal::String.constrained(format: /foo/) & t::Nominal::String.constrained(min_size: 4) }

      it "returns string representation of the type" do
        expect(type.to_s).to eql(
          "#<Dry::Types[Intersection<" \
          "Constrained<Nominal<String> rule=[format?(/foo/)]> & " \
          "Constrained<Nominal<String> rule=[min_size?(4)]>>]>"
        )
      end
    end

    context "intersection tree" do
      let(:type) { t::Nominal::String & t::Nominal::Integer & t::Nominal::Date & t::Nominal::Time }

      it "returns string representation of the type" do
        expect(type.to_s).to eql(
          "#<Dry::Types[Intersection<" \
          "Nominal<String> & " \
          "Nominal<Integer> & " \
          "Nominal<Date> & " \
          "Nominal<Time>" \
          ">]>"
        )
      end
    end
  end

  context "with map type" do
    let(:map_type) { t::Nominal::Hash.map(t::Nominal::Symbol, t::Nominal::String) }

    let(:schema_type) { t.Hash(foo: t::Strict::String) }

    subject(:type) { map_type & schema_type }

    it "rejects invalid input" do
      expect(type.valid?({foo: 1, bar: 1})).to be false
      expect { type[{foo: 1, bar: 1}] }.to raise_error(Dry::Types::SchemaError)
    end
  end

  describe "#meta" do
    context "optional types" do
      let(:meta) { {foo: :bar} }

      subject(:type) { Dry::Types["string"].optional }

      it "uses meta from the right branch" do
        expect(type.meta(meta).meta).to eql(meta)
        expect(type.meta(meta).right.meta).to eql(meta)
      end
    end
  end
end
