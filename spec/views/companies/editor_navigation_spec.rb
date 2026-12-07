require "rails_helper"

RSpec.describe "companies editor navigation", type: :view do
  context "when company is persisted" do
    it "renders the nav" do
      def view.action_name = "edit"
      company = FactoryBot.create(:company)
      render "shared/editor_navigation", record: company
      assert_select "a[href='#{edit_company_path(company)}'][data-active='true']"
      assert_select "a[href='#{logos_company_path(company)}'][data-active='false']"
    end
  end

  context "when company is not persisted" do
    it "does not render the nav" do
      company = FactoryBot.build(:company)
      render "shared/editor_navigation", record: company
      expect(rendered.strip).to eq ""
    end
  end
end
