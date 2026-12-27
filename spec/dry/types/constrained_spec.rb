# frozen_string_literal: true

RSpec.describe Dry::Types::Constrained do
  describe "common nominal behavior" do
    subject(:type) { Dry::Types["string"].constrained(size: 3..12) }

    it_behaves_like Dry::Types::Nominal
    it_behaves_like "Dry::Types::Nominal#meta"
    it_behaves_like "a constrained type"
    it_behaves_like "a composable constructor"
  end

  describe "#[]" do
    subject(:type) do
      Dry::Types["string"].constrained(size: 3..12)
    end

    it "passes when constraints are not violated" do
      expect(type["hello"]).to eql("hello")
    end

    it "raises when a given constraint is violated" do
      expect { type["he"] }.to raise_error(
        Dry::Types::ConstraintError,
        '"he" violates constraints (size?(3..12, "he") failed)'
      )
    end

    it "is aliased as #call" do
      expect(type.call("hello")).to eql("hello")
    end
  end

  describe "#===" do
    subject(:type) do
      Dry::Types["string"].constrained(size: 3..12)
    end

    it "return boolean" do
      expect(type.===("hello")).to eql(true)
      expect(type.===("no")).to eql(false)
    end

    context "in case statement" do
      let(:value) do
        case "awesome"
        when type then "accepted"
        else "invalid"
        end
      end

      it "returns correct value" do
        expect(value).to eql("accepted")
      end
    end
  end

  describe "#to_s" do
    subject(:type) do
      Dry::Types["string"].constrained(size: 3..12)
    end

    it "returns string representation of the type" do
      expect(type.to_s).to eql(
        "#<Dry::Types[Constrained<Nominal<String> " \
        "rule=[type?(String) AND size?(3..12)]>]>"
      )
    end
  end

  context "with a constructor type" do
    subject(:type) do
      Dry::Types["coercible.hash"].constrained(size: 1)
    end

    it_behaves_like Dry::Types::Nominal

    it "passes when constraints are not violated by the coerced value" do
      expect(type[a: 1]).to eql(a: 1)
    end

    it "fails when constraints are violated by coerced value" do
      expect { type[{}] }.to raise_error(
        Dry::Types::ConstraintError,
        "{} violates constraints (size?(1, {}) failed)"
      )
    end

    it "fails when coercion fails" do
      expect { type["foo"] }.to raise_error(
        Dry::Types::CoercionError, /can't convert String into Hash/
      )
    end

    context "constructor fn changes validity" do
      context "from invalid to valid" do
        subject(:type) do
          Dry::Types["strict.integer"].constrained(gt: 1).constructor { |x| x + 1 }
        end

        it "passes" do
          expect(type.valid?(1)).to eql(true)
        end
      end

      context "from valid to invalid" do
        subject(:type) do
          Dry::Types["strict.integer"].constrained(gt: 1).constructor { |x| x - 1 }
        end

        it "fails" do
          expect(type.valid?(2)).to eql(false)
        end
      end
    end
  end

  context "with a wrapping constructor" do
    subject(:type) do
      Dry::Types["coercible.integer"].constructor { |input, t|
        t.("#{input}0") + 10
      }.constrained(gt: 300)
    end

    example "success" do
      expect(type.("30")).to eql(310)
      expect(type.valid?("30")).to be(true)
    end

    example "failure" do
      expect(type.("20") { :fallback }).to eql(:fallback)
      expect(type.valid?("20")).to be(false)
    end
  end

  context "with an optional sum type" do
    subject(:type) do
      Dry::Types["nominal.string"].constrained(size: 4).optional
    end

    it_behaves_like "Dry::Types::Nominal without primitive"

    it "passes when constraints are not violated" do
      expect(type[nil]).to be(nil)
      expect(type["hell"]).to eql("hell")
    end

    it "raises when a given constraint is violated" do
      expect { type["hel"] }.to raise_error(Dry::Types::ConstraintError, /hel/)
    end
  end

  context "with another constrained type" do
    subject(:type) do
      Dry::Types["strict.string"].constrained(size: 4)
    end

    it_behaves_like Dry::Types::Nominal

    it "passes when constraints are not violated" do
      expect(type["hell"]).to eql("hell")
    end

    it "raises when a given constraint is violated" do
      expect { type[nil] }.to raise_error(Dry::Types::ConstraintError, /nil/)
      expect { type["hel"] }.to raise_error(Dry::Types::ConstraintError, /hel/)
    end
  end

  context "with another complex and constrained type" do
    subject(:type) do
      Dry::Types["strict.array"]
        .constrained(size: 3)
        .of(Dry::Types["coercible.string"])
    end

    it_behaves_like Dry::Types::Nominal

    it "passes when constraints are not violated" do
      expect(type[%i[foo bar baz]]).to eql(%w[foo bar baz])
    end

    it "raises when a given constraint is violated" do
      expect { type[%w[foo bar]] }.to raise_error(Dry::Types::ConstraintError)
    end
  end

  context "with an array on a constrained type" do
    subject(:type) do
      Dry::Types["strict.array"]
        .of(Dry::Types["coercible.string"].constrained(min_size: 3))
    end

    it_behaves_like Dry::Types::Nominal

    it "raises when a given constraint is violated" do
      expect { type[%w[a b]] }.to raise_error(Dry::Types::ConstraintError)
    end

    it "coerces values" do
      expect(type.try(%i[foo aa]).input).to eql(%w[foo aa])
    end
  end

  context "with a composed type" do
    let(:t) { Dry.Types }

    %i[& > |].each do |operator|
      context "with #{operator}" do
        let(:type) { t::Integer.public_send(operator, t::Integer) }

        it "returns the outer constraint failure even if the operands accept the input" do
          positive = type.constrained(gt: 0)
          result = positive.try(-1)

          expect(result).to be_failure
          expect(result.input).to eql(-1)
          expect(result.error).to be_a(Dry::Types::ConstraintError)
          expect(result.error.message).to include("gt?(0, -1)")
          expect(positive.try(-1) { :failed }).to be(:failed)
        end
      end
    end

    it "checks the operands before applying a constraint to an intersection" do
      positive = (t::Params::Integer & t::String).constrained(gt: 0)

      expect(positive["2"]).to eql(2)
      expect(positive.try("2").input).to eql(2)
      expect(positive.valid?("2")).to be(true)
      expect(positive.try("oops")).to be_failure
      expect(positive.try("-1").input).to eql(-1)
    end

    it "checks the coerced result of a matching implication" do
      positive = (t::String > t::Params::Integer).constrained(gt: 0)

      expect(positive["2"]).to eql(2)
      expect(positive.try("-1")).to be_failure
      expect(positive.call("-1") { |value| value }).to eql(-1)
    end
  end

  context "defined on optional" do
    subject(:type) do
      Dry::Types["string"].optional.constrained(min_size: 3)
    end

    it "gets applied to the underlying type" do
      expect(type["foo"]).to eql("foo")
      expect { type["fo"] }.to raise_error(Dry::Types::ConstraintError)
      expect(type[nil]).to be_nil
    end
  end

  describe ".lax" do
    it "removes constraints" do
      expect(Dry::Types["string"].lax).to eql(Dry::Types["nominal.string"])
    end
  end

  describe "#meta" do
    subject(:type) do
      Dry::Types["string"].meta(foo: :bar).constructor {}.constrained(max_size: 10)
    end

    it "allows access to meta of the underlying type" do
      expect(type.meta).to eql(foo: :bar)
    end
  end
end
