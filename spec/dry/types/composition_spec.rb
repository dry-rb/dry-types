# frozen_string_literal: true

RSpec.describe Dry::Types::Composition do
  let(:t) { Dry.Types }

  describe "representing nested types" do
    it "distinguishes implication trees that accept different inputs" do
      left = (t::Integer > t::String) > t::Date
      right = t::Integer > (t::String > t::Date)

      expect(left.valid?(:other)).to be(false)
      expect(right.valid?(:other)).to be(true)
      expect(left.name).to eql("(Integer > String) > Date")
      expect(right.name).to eql("Integer > (String > Date)")
      expect(left.inspect).not_to eql(right.inspect)
    end

    it "shows the grouping of mixed operators in type names" do
      expect(((t::Integer | t::String) & t::Date).name).to eql("(Integer | String) & Date")
      expect((t::Integer | (t::String & t::Date)).name).to eql("Integer | (String & Date)")
      expect((t::Integer | t::String | t::Date).name).to eql("Integer | String | Date")
    end

    it "retains grouping through constructors and constraints" do
      branch = (t::Integer | t::String).constructor(&:itself).constrained(included_in: [1, "2"])

      expect((branch & t::Date).name).to eql("(Integer | String) & Date")
    end

    it "retains metadata on a nested composition of the same kind" do
      inner = (t::Nominal::String & t::Nominal::Integer).meta(label: :inner)
      outer = inner & t::Nominal::Date

      expect(outer.inspect).to include("Intersection<Nominal<String> & Nominal<Integer> meta={label: :inner}>")
    end

    it "prints a composition subclass without recursing back into inspect" do
      subclass = Class.new(Dry::Types::Intersection)
      type = subclass.new(t::Nominal::Integer, t::Nominal::String)

      expect(type.inspect).to eql("#<Dry::Types[Intersection<Nominal<Integer> & Nominal<String>>]>")
    end
  end
end
