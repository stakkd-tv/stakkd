require "rails_helper"
require_relative "shared_examples/comments"
require_relative "shared_examples/catalog_changes"
require_relative "shared_examples/rating_summary"
require_relative "shared_examples/actions/history"
require_relative "shared_examples/actions/stacks"
require_relative "shared_examples/actions/collections"
require_relative "shared_examples/actions/ratings"

RSpec.describe "/shows/:show_id/seasons", type: :request do
  let(:show) { FactoryBot.create(:show) }
  let(:number) { 1 }
  let(:valid_attributes) {
    {
      number:,
      translated_name: "Season 1",
      original_name: "Season 1",
      overview: "This is an overview"
    }
  }

  let(:invalid_attributes) {
    valid_attributes.merge({
      number: nil,
      translated_name: nil,
      original_name: nil
    })
  }

  describe "GET /shows/:show_id/seasons/:id" do
    it "renders a disabled rating button beside the image link for an unreleased episode" do
      episode = FactoryBot.create(:episode, original_air_date: Date.current.tomorrow)
      user = FactoryBot.create(:user)
      allow(Current).to receive(:session).and_return(Session.new(user:))
      allow(Current).to receive(:user).and_return(user)

      get show_season_path(episode.season, show_id: episode.show)

      expect(response).to have_http_status(:ok)
      assert_select "dialog[data-controller='rating-dialog']", count: 1
      assert_select "#season_episodes" do
        assert_select "a:has(img) + button[data-rating-button-url-value][disabled]", count: 1
        assert_select "button[data-controller='history-button'] + button[data-controller='more-options']", count: 1
      end
    end

    it "renders the saved score and context for episodes loaded via Turbo" do
      stub_const("SeasonsController::EPISODES_PER_PAGE", 1)
      season = FactoryBot.create(:season)
      FactoryBot.create(:episode, season:, number: 1)
      episode = FactoryBot.create(:episode, season:, number: 2, translated_name: "Second episode")
      user = FactoryBot.create(:user)
      allow(Current).to receive(:session).and_return(Session.new(user:))
      allow(Current).to receive(:user).and_return(user)
      FactoryBot.create(:rating, user:, item: episode, score: 6)

      get show_season_path(season, show_id: season.show, page: 2, format: :turbo_stream)

      expect(response).to have_http_status(:ok)
      fragment = Nokogiri::HTML.fragment(response.body)
      button = fragment.at_css("button[data-rating-button-title-value='Second episode']")
      expect(button["data-rating-button-score-value"]).to eq("6")
      expect(button["data-rating-button-context-value"]).to include(season.show.translated_title, "Episode 2")
      expect(button.previous_element.name).to eq("a")
      expect(button.at_css("[data-rating-button-target='badgeScore']").text).to eq("6")
    end

    it "renders a successful response" do
      season = FactoryBot.create(:season, show:)
      get show_season_url(season, show_id: show)
      expect(response).to be_successful
    end

    it "loads episodes in order and removes the loader after the last page" do
      stub_const("SeasonsController::EPISODES_PER_PAGE", 1)
      season = FactoryBot.create(:season, show:)
      3.downto(1) { |number| FactoryBot.create(:episode, season:, number:) }
      page_two_path = show_season_path(season, show_id: show, page: 2, format: :turbo_stream)
      page_three_path = show_season_path(season, show_id: show, page: 3, format: :turbo_stream)

      get show_season_path(season, show_id: show)
      expect(response).to be_successful
      assert_select "turbo-frame#season_episodes[target='_top'] b.text-pop", count: 1 do |episodes|
        expect(episodes.first.text).to eq("Episode 1")
      end
      assert_select "turbo-frame#load_more_episodes[loading='lazy']", count: 1 do |frames|
        expect(frames.first["src"]).to eq(page_two_path)
      end

      get page_two_path
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      assert_select "turbo-stream[action='append'][target='season_episodes'] b.text-pop", count: 1 do |episodes|
        expect(episodes.first.text).to eq("Episode 2")
      end
      assert_select "turbo-stream[action='replace'][target='load_more_episodes']" do
        assert_select "turbo-frame#load_more_episodes[loading='lazy']", count: 1 do |frames|
          expect(frames.first["src"]).to eq(page_three_path)
        end
      end

      get page_three_path
      assert_select "turbo-stream[action='append'][target='season_episodes'] b.text-pop", count: 1 do |episodes|
        expect(episodes.first.text).to eq("Episode 3")
      end
      assert_select "turbo-stream[action='remove'][target='load_more_episodes']", count: 1
    end

    context "when there is no season with that number" do
      it "responds with 404" do
        get show_season_url(1, show_id: show)
        expect(response).to be_not_found
      end
    end

    it_behaves_like "a record discussion request", :season do
      let(:discussion_path) { show_season_path(discussed_record.show, discussed_record) }
    end
  end

  describe "GET /shows/:show_id/seasons/new" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a successful response" do
        get new_show_season_url(show)
        expect(response).to be_successful
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        get new_show_season_url(show)
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "GET /shows/:show_id/seasons/:id/edit" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a successful response" do
        season = FactoryBot.create(:season, show:)
        get edit_show_season_url(season, show_id: show)
        expect(response).to be_successful
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        season = FactoryBot.create(:season, show:)
        get edit_show_season_url(season, show_id: show)
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "POST /shows/:show_id/seasons" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      context "with valid parameters" do
        it "creates a new Season" do
          post show_seasons_url(show), params: {season: valid_attributes}
          season = Season.includes(:show).last
          expect(season.show).to eq show
          expect(season.number).to eq 1
          expect(season.translated_name).to eq "Season 1"
          expect(season.original_name).to eq "Season 1"
          expect(season.overview).to eq "This is an overview"
        end

        it "redirects to the created seasons's edit page" do
          post show_seasons_url(show), params: {season: valid_attributes}
          expect(response).to redirect_to(edit_show_season_url(Season.last, show_id: show))
        end
      end

      context "with invalid parameters" do
        it "does not create a new season" do
          post show_seasons_url(show), params: {season: invalid_attributes}
          expect(show.seasons.count).to eq 1
          expect(show.seasons.first.number).to eq 0
        end

        it "renders a response with 422 status (i.e. to display the 'new' template)" do
          post show_seasons_url(show), params: {season: invalid_attributes}
          expect(response).to have_http_status(:unprocessable_content)
        end
      end

      context "with season number of 0" do
        let(:number) { 0 }

        it "does not create a new season" do
          post show_seasons_url(show), params: {season: valid_attributes}
          expect(show.seasons.count).to eq 1
          expect(show.seasons.first.number).to eq 0
        end

        it "renders a response with 422 status (i.e. to display the 'new' template)" do
          post show_seasons_url(show), params: {season: valid_attributes}
          expect(response).to have_http_status(:unprocessable_content)
        end
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        post show_seasons_url(show), params: {season: valid_attributes}
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "PATCH /shows/:show_id/seasons/:id" do
    let(:new_attributes) {
      {
        number: 3,
        translated_name: "Season 3",
        original_name: "Season 3",
        overview: "This is season 3"
      }
    }

    context "when user is signed in" do
      let(:user) { FactoryBot.create(:user) }

      before do
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      context "with valid parameters" do
        it "records the signed-in contributor and the overview change" do
          season = show.seasons.create!(valid_attributes)
          original = season.overview
          updated = new_attributes.fetch(:overview)

          expect {
            patch show_season_url(season, show_id: show), params: {season: {overview: updated}}
          }.to change { season.versions.count }.by(1)

          expect(response).to have_http_status(:redirect)
          version = season.versions.find_by!(event: "update")
          expect(version).to have_attributes(whodunnit: user.id.to_s,
            catalog_record_type: "Season", catalog_record_id: season.id)
          expect(version.changeset).to eq("overview" => [original, updated])
        end

        it "updates the requested season" do
          season = show.seasons.create! valid_attributes
          patch show_season_url(season, show_id: show), params: {season: new_attributes}
          season.reload
          expect(season.number).to eq 3
          expect(season.translated_name).to eq "Season 3"
          expect(season.original_name).to eq "Season 3"
          expect(season.overview).to eq "This is season 3"
          expect(season.show).to eq show
        end

        it "redirects to the season" do
          season = show.seasons.create! valid_attributes
          patch show_season_url(season, show_id: show), params: {season: new_attributes}
          expect(response).to have_http_status(:see_other)
          expect(response).to redirect_to(show_season_url(season.reload, show_id: show, format: :html))
        end

        it "renders the full season page and notice after a Turbo submission" do
          season = show.seasons.create! valid_attributes
          headers = {"Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml"}

          patch show_season_url(season, show_id: show), params: {season: new_attributes}, headers: headers
          expect(response).to have_http_status(:see_other)
          follow_redirect!(headers:)

          expect(response.media_type).to eq("text/html")
          assert_select "h3", text: /Season 3/
          expect(response.body).to include("Season was successfully updated.")
        end
      end

      context "with invalid parameters" do
        it "renders a response with 422 status (i.e. to display the 'edit' template)" do
          season = show.seasons.create! valid_attributes
          patch show_season_url(season, show_id: show), params: {season: invalid_attributes}
          expect(response).to have_http_status(:unprocessable_content)
        end
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        season = FactoryBot.create(:season, show:)
        patch show_season_url(season, show_id: show), params: {show: new_attributes}
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "GET /shows/:show_id/seasons/:id/posters" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a successful response" do
        show = FactoryBot.create(:show)
        get posters_show_season_path(show.seasons.first, show_id: show)
        expect(response).to be_successful
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        show = FactoryBot.create(:show)
        get posters_show_season_path(show.seasons.first, show_id: show)
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "GET /shows/:show_id/seasons/:id/cast" do
    it "renders the cast and crew members" do
      show = FactoryBot.create(:show)
      season = show.seasons.first
      FactoryBot.create(:episode, season: season)
      FactoryBot.create(:cast_member, record: season, person: FactoryBot.build(:person, translated_name: "John Doe"), character: "Bob")
      get cast_show_season_path(season, show_id: show)
      assert_select "h4", text: "Cast"
      assert_select "h5", text: "John Doe"
      assert_select "p", text: "Bob (1 episode)"
    end
  end

  it_behaves_like "a model with history actions" do
    let(:record) { FactoryBot.create(:season, :with_premiere_date, date_for_premiere: Date.new(2026, 1, 1)) }

    def perform_add_to_history
      post add_to_history_show_season_path(record, show_id: record.show), params: params
    end

    def perform_remove_from_history
      delete remove_from_history_show_season_path(record, show_id: record.show)
    end

    def mark_as_not_released
      record.episodes.destroy_all
    end
  end

  it_behaves_like "stackable actions" do
    let(:item) { FactoryBot.create(:season) }

    def perform_add_to_stack
      params = {stack_id:}
      post add_to_stack_show_season_path(item, show_id: item.show), params: params
    end

    def perform_create_and_add_to_stack
      params = {stack_name:}
      post create_and_add_to_stack_show_season_path(item, show_id: item.show), params: params
    end

    def perform_remove_from_stack
      params = {stack_id:}
      delete remove_from_stack_show_season_path(item, show_id: item.show), params: params
    end

    def perform_load_more_top_stacks(format: :html)
      get load_more_top_stacks_show_season_path(item, show_id: item.show, format: format)
    end

    def perform_add_to_watchlist
      post add_to_watchlist_show_season_path(item, show_id: item.show)
    end

    def perform_remove_from_watchlist
      delete remove_from_watchlist_show_season_path(item, show_id: item.show)
    end
  end

  it_behaves_like "a model with collection actions" do
    let(:record) { FactoryBot.create(:season, :with_premiere_date) }

    context "with a partly owned season" do
      let(:record) { FactoryBot.create(:season, :with_premiere_date) }
      let(:first) { record.episodes.first }
      let!(:second) { FactoryBot.create(:episode, season: record, number: 2) }

      it "uses the explicit owned-only scope and updates episode and ancestor states" do
        Manage::Collection.new(user).add!(first)
        post collection_action_path("add_to_collection"), params: {scope: "owned", custom_formats: ["VHS"]}
        expect(response).to have_http_status(:ok)
        expect(user.collection_items.count).to eq(1)
        expect(response.parsed_body["formats"].find { |format| format["name"] == "VHS" }["count"]).to eq(1)
        expect(response.parsed_body["affected_items"]).to include("Episode:#{first.id}" => "completed", "Episode:#{second.id}" => "none", "Show:#{record.show_id}" => "partial")
      end
    end
  end

  it_behaves_like "a model with rating actions" do
    let(:record) { FactoryBot.create(:season, :with_premiere_date) }
  end

  it_behaves_like "a media page with a rating summary", 2 do
    let(:record) { FactoryBot.create(:season, :with_premiere_date) }
  end

  it_behaves_like "public catalog changes", :season do
    let(:changes_path) { changes_show_season_path(record.show, record) }
  end
end
