require "rails_helper"

RSpec.describe "Header navigation", type: :request do
  before do
    user = FactoryBot.create(:user, :confirmed)
    allow(Current).to receive(:session).and_return(Session.new(user:))
    allow(Current).to receive(:user).and_return(user)
  end

  %i[movie show season episode company franchise person].each do |type|
    it "renders #{type} editor navigation once, inside the header" do
      record = FactoryBot.create(type)
      get public_send("edit_#{record.route_name}_path", record.records_for_polymorphic_paths)

      expect(response).to have_http_status(:ok)
      assert_select "nav[aria-label='Editor navigation']", count: 1
      assert_select "header nav[aria-label='Editor navigation'] a[data-active='true']", text: "Details", count: 1
      assert_select ".form nav", count: 0
    end
  end

  it "keeps Details active when an update fails validation" do
    company = FactoryBot.create(:company)
    patch company_path(company), params: {company: {name: ""}}

    expect(response).to have_http_status(:unprocessable_content)
    assert_select "header nav a[data-active='true']", text: "Details", count: 1
  end

  it "shows editor tabs on image, related-data, and releases editors" do
    movie = FactoryBot.create(:movie)
    {
      posters_movie_path(movie) => "Posters",
      movie_alternative_names_path(movie) => "Alternative Names",
      editor_movie_releases_path(movie) => "Releases"
    }.each do |path, active_label|
      get path
      expect(response).to have_http_status(:ok)
      assert_select "nav[aria-label='Editor navigation']", count: 1
      assert_select "header nav a[data-active='true']", text: active_label, count: 1
    end
  end

  it "omits editor tabs from public pages even when signed in" do
    movie = FactoryBot.create(:movie)
    [posters_movie_galleries_path(movie), backgrounds_movie_galleries_path(movie),
      logos_movie_galleries_path(movie), videos_movie_galleries_path(movie),
      movie_releases_path(movie), cast_movie_path(movie), changes_movie_path(movie)].each do |path|
      get path
      expect(response).to have_http_status(:ok)
      assert_select "nav[aria-label='Editor navigation']", count: 0
      assert_select "a[href='#{edit_movie_path(movie)}']", count: 0
    end
  end

  it "omits tabs from new records, including nested season and episode headers" do
    season = FactoryBot.create(:season)
    [new_movie_path, new_company_path, new_show_season_path(season.show),
      new_show_season_episode_path(season.show, season)].each do |path|
      get path
      expect(response).to have_http_status(:ok)
      assert_select "nav[aria-label='Editor navigation']", count: 0
    end
  end
end
