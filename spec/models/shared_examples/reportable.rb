RSpec.shared_examples_for "a reportable model" do
  describe "associations" do
    it { should have_many(:reports) }
  end

  describe "#destroy!" do
    it "removes all reports on the destroyed target and preserves unrelated reports" do
      FactoryBot.create(:report, reportable:)
      FactoryBot.create(:report, :dismissed, reportable:)
      surviving = FactoryBot.create(:report)

      reportable.destroy!

      expect(Report.where(reportable:)).to be_empty
      expect(Report.exists?(surviving.id)).to be true
    end
  end
end
