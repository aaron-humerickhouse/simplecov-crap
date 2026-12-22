# frozen_string_literal: true

RSpec.describe SimpleCov::Crap::ComplexityCounter do
  def def_nodes(src)
    nodes = []
    finder = Class.new(Prism::Visitor) do
      define_method(:visit_def_node) do |node|
        nodes << node
        super(node)
      end
    end
    Prism.parse(src).value.accept(finder.new)
    nodes
  end

  def complexity(src)
    described_class.count(def_nodes(src).first)
  end

  it "scores a straight-line method as 1" do
    expect(complexity("def m; 1; end")).to eq(1)
  end

  it "counts if, &&, elsif, when, ||=, ternary in blocks, rescue clauses and while" do
    src = <<~RUBY
      def m(a, b)
        if a && b
          1
        elsif a
          2
        end
        case b
        when 1 then 3
        when 2 then 4
        end
        x ||= 5
        [1].each { |i| i > 0 ? i : 0 }
        begin; risky; rescue ArgumentError; 1; rescue; 2; end
        while false; end
      end
    RUBY
    expect(complexity(src)).to eq(11)
  end

  it "counts each pattern-matching in clause" do
    expect(complexity("def m(x); case x; in Integer then 1; in String then 2; end; end")).to eq(3)
  end

  it "counts unless, or, until and for" do
    expect(complexity("def m(a, b); return 1 unless a or b; until a; end; for i in b; end; end")).to eq(5)
  end

  it "counts &&= and rescue modifiers" do
    expect(complexity("def m; @x &&= 1; risky rescue nil; end")).to eq(3)
  end

  it "does not count safe navigation" do
    expect(complexity("def m(a); a&.b; end")).to eq(1)
  end

  it "does not add a nested def to its parent, and scores the nested def on its own" do
    outer, inner = def_nodes("def outer; def inner; a ? 1 : 2; end; b ? 1 : 2; end")
    expect(described_class.count(outer)).to eq(2)
    expect(described_class.count(inner)).to eq(2)
  end

  it "counts branches inside blocks and lambdas toward the enclosing method" do
    expect(complexity("def m; define_method(:x) { a ? 1 : 2 }; -> { b ? 1 : 2 }; end")).to eq(3)
  end

  it "counts branches in parameter defaults" do
    expect(complexity("def m(a = b ? 1 : 2); a; end")).to eq(2)
  end
end
