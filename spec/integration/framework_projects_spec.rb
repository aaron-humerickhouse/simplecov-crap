# frozen_string_literal: true

RSpec.describe "Running under real test frameworks", :integration do
  def describe_failure(run)
    "exit #{run.status.exitstatus}\n--- stdout\n#{run.stdout}\n--- stderr\n#{run.stderr}"
  end

  %w[rspec_project minitest_project].each do |project|
    context project do
      it "scores methods and exits 0 by default" do
        run = FixtureRunner.run(project)
        expect(run.status.exitstatus).to eq(0), describe_failure(run)
        expect(run.method("Calc#classify")).to include("score" => 30.0, "complexity" => 5, "coverage" => 0.0,
                                                       "violation" => true)
        expect(run.method("Calc#add")).to include("coverage" => 1.0)
        expect(run.stdout).to include("Total CRAP")
      end

      it "exits 1 when failing on thresholds" do
        run = FixtureRunner.run(project, "CRAP_FAIL" => "1")
        expect(run.status.exitstatus).to eq(1), describe_failure(run)
        expect(run.stderr).to include("CRAP thresholds exceeded")
      end

      it "keeps a failing test run failing" do
        run = FixtureRunner.run(project, "FIXTURE_FAIL" => "1")
        expect(run.status.exitstatus).not_to eq(0), describe_failure(run)
      end

      it "keeps a failing test run failing when also failing on thresholds, and still writes the report" do
        run = FixtureRunner.run(project, "FIXTURE_FAIL" => "1", "CRAP_FAIL" => "1")
        expect(run.status.exitstatus).not_to eq(0), describe_failure(run)
        expect(run.json).not_to be_nil
      end
    end
  end

  context "start_project (SimpleCov::Crap.start)" do
    it "starts SimpleCov with both SimpleCov's HTML and the CRAP reports" do
      run = FixtureRunner.run("start_project")
      expect(run.status.exitstatus).to eq(0), describe_failure(run)
      expect(run.method("Calc#classify")).to include("score" => 30.0)
      expect(File.exist?(File.join(run.project_dir, "coverage", "index.html"))).to be(true)
    end

    it "exits 1 when failing on thresholds" do
      run = FixtureRunner.run("start_project", "CRAP_FAIL" => "1")
      expect(run.status.exitstatus).to eq(1), describe_failure(run)
    end
  end
end
