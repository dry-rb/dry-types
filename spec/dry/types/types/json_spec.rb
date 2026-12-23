# frozen_string_literal: true

RSpec.describe Dry::Types::Nominal do
  describe "json.nil" do
    subject(:type) { Dry::Types["json.nil"] }

    it_behaves_like "a constrained type", inputs: [
      Object.new, "foo", %w[foo]
    ]

    it "rejects empty string" do
      expect(type.("") { :fallback }).to eql(:fallback)
    end
  end

  describe "json.date" do
    subject(:type) { Dry::Types["json.date"] }

    it_behaves_like "a constrained type", inputs: [
      Object.new, "not-a-date"
    ]

    it "coerces to a date" do
      expect(type["2015-11-26"]).to eql(Date.new(2015, 11, 26))
    end

    it "accepts date" do
      date = Date.new(2015, 11, 26)

      expect(type[date]).to be(date)
    end
  end

  describe "json.date_time" do
    subject(:type) { Dry::Types["json.date_time"] }

    it_behaves_like "a constrained type", inputs: [
      Object.new, "not-a-date-time"
    ]

    it "coerces to a date time" do
      expect(type["2015-11-26 12:00:00"]).to eql(DateTime.new(2015, 11, 26, 12))
    end

    it "accepts datetime" do
      datetime = DateTime.new(2015, 11, 26, 12)
      expect(type[datetime]).to be(datetime)
    end
  end

  describe "json.time" do
    subject(:type) { Dry::Types["json.time"] }

    it_behaves_like "a constrained type", inputs: [
      Object.new, "not-a-time"
    ]

    it "coerces to a time" do
      expect(type["2015-11-26 12:00:00"]).to eql(Time.new(2015, 11, 26, 12))
    end

    it "accepts time" do
      time = Time.new(2015, 11, 26, 12)
      expect(type[time]).to be(time)
    end

    it "rejects nonexistent calendar dates" do
      [
        "2026-02-30",
        "2026-02-30T10:00:00Z",
        "2025-02-29",
        "2026-04-31 12:00",
        "Feb 30 2026",
        "30 Feb 2026",
        "2026/02/30",
        "20260230"
      ].each do |input|
        expect { type[input] }.to raise_error(Dry::Types::CoercionError, "invalid date")
      end
    end

    it "checks Feb 29 without a year against the current year" do
      year = Date.today.year

      if Date.leap?(year)
        expect(type["Feb 29"]).to eql(Time.new(year, 2, 29))
      else
        expect { type["Feb 29"] }.to raise_error(Dry::Types::CoercionError, "invalid date")
      end
    end

    it "keeps accepting existing dates and time-only strings" do
      expect(type["2024-02-29"]).to eql(Time.new(2024, 2, 29))
      expect(type["2026-12-31 23:59:59"]).to eql(Time.new(2026, 12, 31, 23, 59, 59))
      expect(type["12:30"]).to eql(Time.new(Date.today.year, Date.today.month, Date.today.day, 12, 30))
    end
  end

  describe "json.decimal" do
    subject(:type) { Dry::Types["json.decimal"] }

    it_behaves_like "a constrained type", inputs: [
      Object.new, nil, "", "not-a-decimal"
    ]

    it "coerces strings to a decimal" do
      expect(type["3.12"]).to eql(BigDecimal("3.12"))
    end

    it "coerces floats to a decimal" do
      expect(type[3.12]).to eql(BigDecimal("3.12"))
    end
  end

  describe "json.array" do
    subject(:type) { Dry::Types["json.array"].of(Dry::Types["nominal.integer"]) }

    it_behaves_like "a constrained type", inputs: [
      Object.new, "not-an-array"
    ]
  end

  describe "json.hash" do
    subject(:type) { Dry::Types["json.hash"].schema(age: Dry::Types["nominal.integer"]) }

    it_behaves_like "a constrained type", inputs: [
      Object.new, "not-a-hash"
    ]
  end

  describe "json.symbol" do
    subject(:type) { Dry::Types["json.symbol"] }

    it_behaves_like "a constrained type", inputs: [
      Object.new, 1
    ]

    it "coerces to a symbol" do
      expect(type["a"]).to eql(:a)
    end
  end
end
