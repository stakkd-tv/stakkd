require "rails_helper"

RSpec.describe "people editor navigation", type: :view do
  context "when person is persisted" do
    it "renders the nav" do
      def view.action_name = "edit"
      person = FactoryBot.create(:person)
      render "shared/editor_navigation", record: person
      assert_select "a[href='#{edit_person_path(person)}'][data-active='true']"
      assert_select "a[href='#{images_person_path(person)}'][data-active='false']"
    end
  end

  context "when person is not persisted" do
    it "does not render the nav" do
      person = FactoryBot.build(:person)
      render "shared/editor_navigation", record: person
      expect(rendered.strip).to eq ""
    end
  end
end
