require "rails_helper"

RSpec.describe "episodes editor navigation", type: :view do
  context "when episode is persisted" do
    it "renders the nav" do
      def view.action_name = "edit"
      episode = FactoryBot.create(:episode)
      render "shared/editor_navigation", record: episode
      assert_select "a[href='#{edit_show_season_episode_path(episode, season_id: episode.season, show_id: episode.show)}'][data-active='true']"
      assert_select "a[href='#{backgrounds_show_season_episode_path(episode, season_id: episode.season, show_id: episode.show)}'][data-active='false']"
      assert_select "a[href='#{show_season_episode_guest_stars_path(episode, season_id: episode.season, show_id: episode.show)}'][data-active='false']"
      assert_select "a[href='#{show_season_episode_crew_members_path(episode, season_id: episode.season, show_id: episode.show)}'][data-active='false']"
      assert_select "a[href='#{show_season_episode_videos_path(episode, season_id: episode.season, show_id: episode.show)}'][data-active='false']"
    end
  end

  context "when episode is not persisted" do
    it "does not render the nav" do
      episode = FactoryBot.build(:episode)
      render "shared/editor_navigation", record: episode
      expect(rendered.strip).to eq ""
    end
  end
end
