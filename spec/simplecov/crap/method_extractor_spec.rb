# frozen_string_literal: true

RSpec.describe SimpleCov::Crap::MethodExtractor do
  def extract(src)
    described_class.extract(source: src, path: "example.rb")
  end

  describe "naming" do
    it "qualifies instance, self. and class << self methods with their namespace" do
      src = <<~RUBY
        module A
          class B
            def x; end
            def self.y; end
            class << self
              def z; end
            end
          end
        end
      RUBY
      expect(extract(src).map(&:name)).to eq(["A::B#x", "A::B.y", "A::B.z"])
    end

    it "uses a compact class path as written" do
      expect(extract("class A::B; def x; end; end").map(&:name)).to eq(["A::B#x"])
    end

    it "names top-level methods on Object" do
      expect(extract("def t; end").map(&:name)).to eq(["Object#t"])
    end

    it "names methods in Struct.new / Class.new / Data.define blocks after the constant" do
      src = <<~RUBY
        module A
          Point = Struct.new(:x) do
            def norm; end
          end
          Thing = Class.new { def go; end }
        end
      RUBY
      expect(extract(src).map(&:name)).to eq(["A::Point#norm", "A::Thing#go"])
    end

    it "names methods on other receivers by the receiver's source" do
      expect(extract("class C; def obj.w; end; end").map(&:name)).to eq(["obj.w"])
    end
  end

  describe "line ranges" do
    it "records start and end lines of a multi-line def" do
      record = extract("# comment\ndef x\n  1\nend\n").first
      expect(record.start_line).to eq(2)
      expect(record.end_line).to eq(4)
      expect(record.endless).to be(false)
      expect(record.single_line?).to be(false)
    end

    it "marks endless defs" do
      record = extract("def e = 1").first
      expect(record.endless).to be(true)
      expect(record.single_line?).to be(true)
    end

    it "records nested def ranges as exclusions on the parent" do
      src = <<~RUBY
        def outer
          def inner
            1
          end
        end
      RUBY
      outer, inner = extract(src)
      expect(outer.name).to eq("Object#outer")
      expect(outer.excluded_ranges).to eq([2..4])
      expect(inner.name).to eq("Object#inner")
      expect(inner.excluded_ranges).to eq([])
    end
  end

  it "fills in complexity" do
    expect(extract("def m(a); a ? 1 : 2; end").first.complexity).to eq(2)
  end

  it "raises ParseError for invalid Ruby" do
    expect { extract("def x(") }.to raise_error(SimpleCov::Crap::ParseError, /example\.rb/)
  end

  it "raises ParseError for ERB templates" do
    expect { extract("<% if x %>hi<% end %>") }.to raise_error(SimpleCov::Crap::ParseError)
  end
end
