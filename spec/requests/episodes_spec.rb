require "rails_helper"
require_relative "shared_examples/comments"
require_relative "shared_examples/catalog_changes"
require_relative "shared_examples/rating_summary"
require_relative "shared_examples/actions/history"
require_relative "shared_examples/actions/stacks"
require_relative "shared_examples/actions/collections"
require_relative "shared_examples/actions/ratings"

RSpec.describe "/shows/:show_id/seasons/:season_id/episodes", type: :request do
  let(:season) { FactoryBot.create(:season) }
  let(:valid_attributes) {
    {
      number: 1,
      translated_name: "Episode 1",
      original_name: "Episode 1",
      overview: "This is an overview",
      original_air_date: Date.new(2022, 1, 1),
      episode_type: Episode::STANDARD,
      runtime: 10,
      production_code: 304,
      imdb_id: "tt000000"
    }
  }

  let(:invalid_attributes) {
    valid_attributes.merge({
      translated_name: nil,
      original_name: nil,
      episode_type: nil
    })
  }

  describe "GET /shows/:show_id/seasons/:season_id/episodes/:id" do
    it "omits the inline rating picker for an unreleased episode" do
      user = FactoryBot.create(:user)
      allow(Current).to receive(:session).and_return(Session.new(user:))
      allow(Current).to receive(:user).and_return(user)
      unreleased = FactoryBot.create(:episode, season:, original_air_date: Date.current.tomorrow)

      get show_season_episode_path(unreleased, season_id: season, show_id: season.show)

      assert_select "[data-rating-url-value]", count: 0
    end

    it "renders a successful response" do
      episode = FactoryBot.create(:episode, season:)
      get show_season_episode_url(episode, season_id: season, show_id: season.show)
      expect(response).to be_successful
    end

    context "when there is no episode with that number" do
      it "responds with 404" do
        get show_season_episode_url(1, season_id: season, show_id: season.show)
        expect(response).to be_not_found
      end
    end

    it_behaves_like "a record discussion request", :episode do
      let(:discussion_path) { show_season_episode_path(discussed_record.season.show, discussed_record.season, discussed_record) }
    end
  end

  describe "GET /shows/:show_id/seasons/:season_id/episodes/new" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a successful response" do
        get new_show_season_episode_url(season, show_id: season.show)
        expect(response).to be_successful
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        get new_show_season_episode_url(season, show_id: season.show)
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "GET /shows/:show_id/seasons/:season_id/episodes/:id/edit" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a successful response" do
        episode = FactoryBot.create(:episode, season:)
        get edit_show_season_episode_url(episode, season_id: season, show_id: season.show)
        expect(response).to be_successful
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        episode = FactoryBot.create(:episode, season:)
        get edit_show_season_episode_url(episode, season_id: season, show_id: season.show)
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "POST /shows/:show_id/seasons/:season_id/episodes" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      context "with valid parameters" do
        it "creates a new Episode" do
          post show_season_episodes_url(season.show, season), params: {episode: valid_attributes}
          episode = Episode.includes(:season).last
          expect(episode.season).to eq season
          expect(episode.number).to eq 1
          expect(episode.translated_name).to eq "Episode 1"
          expect(episode.original_name).to eq "Episode 1"
          expect(episode.overview).to eq "This is an overview"
          expect(episode.original_air_date).to eq Date.new(2022, 1, 1)
          expect(episode.episode_type).to eq Episode::STANDARD
          expect(episode.runtime).to eq 10
          expect(episode.production_code).to eq "304"
          expect(episode.imdb_id).to eq "tt000000"
        end

        it "redirects to the created episodes's edit page" do
          post show_season_episodes_url(season.show, season), params: {episode: valid_attributes}
          expect(response).to redirect_to(edit_show_season_episode_url(Episode.last, season_id: season, show_id: season.show))
        end
      end

      context "with invalid parameters" do
        it "does not create a new episode" do
          post show_season_episodes_url(season.show, season), params: {episode: invalid_attributes}
          expect(season.episodes.count).to eq 0
        end

        it "renders a response with 422 status (i.e. to display the 'new' template)" do
          post show_season_episodes_url(season.show, season), params: {episode: invalid_attributes}
          expect(response).to have_http_status(:unprocessable_content)
        end
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        post show_season_episodes_url(season.show, season), params: {episode: valid_attributes}
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "PATCH /shows/:show_id/seasons/:season_id/episodes/:id" do
    let(:new_attributes) {
      {
        number: 2,
        translated_name: "Episode 2",
        original_name: "Episode 2",
        overview: "This is an overview update",
        original_air_date: Date.new(2022, 1, 2),
        episode_type: Episode::MID_SEASON_FINALE,
        runtime: 11,
        production_code: 305,
        imdb_id: "tt000001"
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
          episode = season.episodes.create!(valid_attributes)
          original = episode.overview
          updated = new_attributes.fetch(:overview)

          expect {
            patch show_season_episode_url(episode, season_id: season, show_id: season.show), params: {episode: {overview: updated}}
          }.to change { episode.versions.count }.by(1)

          expect(response).to have_http_status(:redirect)
          version = episode.versions.find_by!(event: "update")
          expect(version).to have_attributes(whodunnit: user.id.to_s,
            catalog_record_type: "Episode", catalog_record_id: episode.id)
          expect(version.changeset).to eq("overview" => [original, updated])
        end

        it "updates the requested episode" do
          episode = season.episodes.create! valid_attributes
          patch show_season_episode_url(episode, season_id: season, show_id: season.show), params: {episode: new_attributes}
          episode.reload
          expect(episode.season).to eq season
          expect(episode.number).to eq 2
          expect(episode.translated_name).to eq "Episode 2"
          expect(episode.original_name).to eq "Episode 2"
          expect(episode.overview).to eq "This is an overview update"
          expect(episode.original_air_date).to eq Date.new(2022, 1, 2)
          expect(episode.episode_type).to eq Episode::MID_SEASON_FINALE
          expect(episode.runtime).to eq 11
          expect(episode.production_code).to eq "305"
          expect(episode.imdb_id).to eq "tt000001"
        end

        it "redirects to the episode" do
          episode = season.episodes.create! valid_attributes
          patch show_season_episode_url(episode, season_id: season, show_id: season.show), params: {episode: new_attributes}
          expect(response).to redirect_to(show_season_episode_url(episode.reload, season_id: season, show_id: season.show))
        end
      end

      context "with invalid parameters" do
        it "renders a response with 422 status (i.e. to display the 'edit' template)" do
          episode = season.episodes.create! valid_attributes
          patch show_season_episode_url(episode, season_id: season, show_id: season.show), params: {episode: invalid_attributes}
          expect(response).to have_http_status(:unprocessable_content)
        end
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        episode = season.episodes.create! valid_attributes
        patch show_season_episode_url(episode, season_id: season, show_id: season.show), params: {episode: new_attributes}
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "GET /shows/:show_id/seasons/:season_id/episodes/:id/backgrounds" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a successful response" do
        episode = FactoryBot.create(:episode)
        get backgrounds_show_season_episode_path(episode, season_id: episode.season, show_id: episode.show)
        expect(response).to be_successful
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        episode = FactoryBot.create(:episode)
        get backgrounds_show_season_episode_path(episode, season_id: episode.season, show_id: episode.show)
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "GET /shows/:show_id/seasons/:season_id/episodes/:id/cast" do
    it "renders the cast and crew members" do
      show = FactoryBot.create(:show)
      episode = FactoryBot.create(:episode, season: show.seasons.first)
      FactoryBot.create(:cast_member, record: episode, person: FactoryBot.build(:person, translated_name: "John Doe"), character: "Bob")
      FactoryBot.create(:crew_member, record: episode, person: FactoryBot.build(:person, translated_name: "Charlie Doe"), job: FactoryBot.build(:job, department: "Art", name: "Painter"))
      get cast_show_season_episode_path(episode, season_id: episode.season, show_id: show)
      assert_select "h4", text: "Cast"
      assert_select "h5", text: "John Doe"
      assert_select "p", text: "Bob"

      assert_select "h4", text: "Art"
      assert_select "h5", text: "Charlie Doe"
      assert_select "p", text: "Painter"
    end
  end

  it_behaves_like "a model with history actions" do
    let(:record) { FactoryBot.create(:episode, original_air_date: Date.new(2026, 1, 1)) }

    def perform_add_to_history
      post add_to_history_show_season_episode_path(record, season_id: record.season, show_id: record.show), params: params
    end

    def perform_remove_from_history
      delete remove_from_history_show_season_episode_path(record, season_id: record.season, show_id: record.show)
    end

    def mark_as_not_released
      record.update(original_air_date: nil)
    end
  end

  it_behaves_like "stackable actions" do
    let(:item) { FactoryBot.create(:episode) }

    def perform_add_to_stack
      params = {stack_id:}
      post add_to_stack_show_season_episode_path(item, season_id: item.season, show_id: item.show), params: params
    end

    def perform_create_and_add_to_stack
      params = {stack_name:}
      post create_and_add_to_stack_show_season_episode_path(item, season_id: item.season, show_id: item.show), params: params
    end

    def perform_remove_from_stack
      params = {stack_id:}
      delete remove_from_stack_show_season_episode_path(item, season_id: item.season, show_id: item.show), params: params
    end

    def perform_load_more_top_stacks(format: :html)
      get load_more_top_stacks_show_season_episode_path(item, season_id: item.season, show_id: item.show, format: format)
    end

    def perform_add_to_watchlist
      post add_to_watchlist_show_season_episode_path(item, season_id: item.season, show_id: item.show)
    end

    def perform_remove_from_watchlist
      delete remove_from_watchlist_show_season_episode_path(item, season_id: item.season, show_id: item.show)
    end
  end

  it_behaves_like "a model with collection actions" do
    let(:record) { FactoryBot.create(:episode) }
  end

  it_behaves_like "a model with rating actions" do
    let(:record) { FactoryBot.create(:episode) }
  end

  it_behaves_like "a media page with a rating summary", 1 do
    let(:record) { FactoryBot.create(:episode) }
  end

  it_behaves_like "public catalog changes", :episode do
    let(:changes_path) { changes_show_season_episode_path(record.season.show, record.season, record) }
  end
end
