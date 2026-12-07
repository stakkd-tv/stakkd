require "rails_helper"

RSpec.describe "seasons editor navigation", type: :view do
  context "when season is persisted" do
    it "renders the nav" do
      def view.action_name = "edit"
      show = FactoryBot.create(:show)
      season = show.seasons.first
      render "shared/editor_navigation", record: season
      assert_select "a[href='#{edit_show_season_path(season, show_id: show)}'][data-active='true']"
      assert_select "a[href='#{posters_show_season_path(season, show_id: show)}'][data-active='false']"
      assert_select "a[href='#{show_season_season_regulars_path(season, show_id: show)}'][data-active='false']"
      assert_select "a[href='#{show_season_videos_path(season, show_id: show)}'][data-active='false']"
    end
  end

  context "when season is not persisted" do
    it "does not render the nav" do
      season = FactoryBot.build(:season)
      render "shared/editor_navigation", record: season
      expect(rendered.strip).to eq ""
    end
  end
end
