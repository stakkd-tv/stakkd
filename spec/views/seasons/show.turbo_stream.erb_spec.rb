require "rails_helper"

RSpec.describe "seasons/show.turbo_stream", type: :view do
  before do
    def view.authenticated? = false
    def view.current_user = nil
    @season = FactoryBot.create(:season)
    FactoryBot.create(:episode, season: @season, number: 1)
    episode = FactoryBot.create(:episode, season: @season, number: 2)
    FactoryBot.create(:rating, item: episode, score: 9)
    assign(:show, @season.show)
    assign(:season, @season)
    assign(:episodes, @season.ordered_episodes.paginate(page: 2, per_page: 1))
    assign(:collection_statuses, {})
    assign(:rating_scores, {})
    assign(:episode_watch_statuses, {})
    assign(:watchlisted_episodes, [])
  end

  it "appends episode rows and removes the finished loader without rendering a chart" do
    render template: "seasons/show", formats: [:turbo_stream]

    assert_select "turbo-stream[action='append'][target='season_episodes'] b.text-pop", count: 1, text: "Episode 2"
    assert_select "turbo-stream[action='remove'][target='load_more_episodes']", count: 1
    expect(rendered).not_to include("data-rating-chart")
  end
end
