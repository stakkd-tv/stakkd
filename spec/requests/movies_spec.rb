require "rails_helper"
require_relative "shared_examples/comments"
require_relative "shared_examples/catalog_changes"
require_relative "shared_examples/rating_summary"
require_relative "shared_examples/actions/history"
require_relative "shared_examples/actions/stacks"
require_relative "shared_examples/actions/collections"
require_relative "shared_examples/actions/ratings"

RSpec.describe "Movies", type: :request do
  let(:country) { FactoryBot.create(:country) }
  let(:language) { FactoryBot.create(:language) }
  let(:valid_attributes) {
    {
      language_id: language.id,
      country_id: country.id,
      original_title: "Back to the Future",
      translated_title: "Back to the Future",
      overview: "This is an overview",
      status: "released",
      runtime: 100,
      revenue: 100000000,
      budget: 100000000,
      homepage: "https://google.com",
      imdb_id: "tt0000000"
    }
  }

  let(:invalid_attributes) {
    valid_attributes.merge({
      language_id: nil,
      country_id: nil,
      translated_title: nil,
      original_title: nil,
      runtime: nil,
      revenue: nil,
      budget: nil,
      status: "invalid"
    })
  }

  describe "GET /movies" do
    it "renders a successful response" do
      get movies_url
      expect(response).to be_successful
    end
  end

  describe "GET /movies/:id" do
    it "renders the saved score beneath the movie's actions for the owner" do
      user = FactoryBot.create(:user)
      allow(Current).to receive(:session).and_return(Session.new(user:))
      allow(Current).to receive(:user).and_return(user)
      rating = FactoryBot.create(:rating, user:, score: 8)
      get movie_path(rating.item)

      expect(response).to have_http_status(:ok)
      assert_select "[data-rating-url-value='#{set_rating_movie_path(rating.item)}']" do
        assert_select "button[data-rating-target='star']", count: 10
        assert_select "button[data-score='8'][aria-pressed='true']", count: 1
        assert_select "button[data-filled='true']", count: 8
      end
    end

    it "renders one shared rating dialog and no inline rating picker for a guest" do
      get movie_path(FactoryBot.create(:movie, :with_release_date))

      assert_select "dialog[data-controller='rating-dialog']", count: 1
      assert_select "[data-rating-url-value]", count: 0
    end

    it "renders a successful response" do
      movie = FactoryBot.create(:movie)
      get movie_url(movie)
      expect(response).to be_successful
    end

    it_behaves_like "a record discussion request", :movie do
      let(:discussion_path) { movie_path(discussed_record) }
    end
  end

  describe "GET /movies/new" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a successful response" do
        get new_movie_url
        expect(response).to be_successful
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        get new_movie_url
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "GET /movies/:id/edit" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a successful response" do
        movie = FactoryBot.create(:movie)
        get edit_movie_url(movie)
        expect(response).to be_successful
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        movie = FactoryBot.create(:movie)
        get edit_movie_url(movie)
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "POST /movies" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      context "with valid parameters" do
        it "creates a new Movie" do
          post movies_url, params: {movie: valid_attributes}
          movie = Movie.includes(:language, :country).last
          expect(movie.language).to eq language
          expect(movie.country).to eq country
          expect(movie.original_title).to eq "Back to the Future"
          expect(movie.translated_title).to eq "Back to the Future"
          expect(movie.overview).to eq "This is an overview"
          expect(movie.status).to eq "released"
          expect(movie.runtime).to eq 100
          expect(movie.revenue).to eq 100000000
          expect(movie.budget).to eq 100000000
          expect(movie.homepage).to eq "https://google.com"
          expect(movie.imdb_id).to eq "tt0000000"
        end

        it "redirects to the created movie's edit page" do
          post movies_url, params: {movie: valid_attributes}
          expect(response).to redirect_to(edit_movie_url(Movie.last))
        end
      end

      context "with invalid parameters" do
        it "does not create a new movie" do
          expect {
            post movies_path, params: {movie: invalid_attributes}
          }.to change(Movie, :count).by(0)
        end

        it "renders a response with 422 status (i.e. to display the 'new' template)" do
          post movies_path, params: {movie: invalid_attributes}
          expect(response).to have_http_status(:unprocessable_content)
        end
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        post movies_path, params: {movie: valid_attributes}
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "PATCH /movies/:id" do
    let(:new_attributes) {
      {
        original_title: "Berk to the Future",
        translated_title: "Berk to the Future",
        overview: "This is a new overview",
        status: "cancelled",
        runtime: 110,
        revenue: 150000000,
        budget: 140000000,
        homepage: "https://github.com",
        imdb_id: "tt0000001"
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
        it "updates the requested movie" do
          movie = Movie.create! valid_attributes
          patch movie_url(movie), params: {movie: new_attributes}
          movie.reload
          expect(movie.original_title).to eq "Berk to the Future"
          expect(movie.translated_title).to eq "Berk to the Future"
          expect(movie.overview).to eq "This is a new overview"
          expect(movie.status).to eq "cancelled"
          expect(movie.runtime).to eq 110
          expect(movie.revenue).to eq 150000000
          expect(movie.budget).to eq 140000000
          expect(movie.homepage).to eq "https://github.com"
          expect(movie.imdb_id).to eq "tt0000001"
        end

        it "redirects to the movie" do
          movie = Movie.create! valid_attributes
          patch movie_url(movie), params: {movie: new_attributes}
          expect(response).to redirect_to(movie_url(movie))
        end

        it "records the signed-in contributor and the overview change" do
          user.update!(private: true)
          movie = Movie.create!(valid_attributes)

          expect {
            patch movie_path(movie), params: {movie: {overview: "A new overview"}}
          }.to change { movie.versions.count }.by(1)

          expect(response).to redirect_to(movie_url(movie))
          version = movie.versions.find_by!(event: "update")
          expect(version).to have_attributes(
            event: "update", whodunnit: user.id.to_s,
            catalog_record_type: "Movie", catalog_record_id: movie.id
          )
          expect(version.changeset).to eq("overview" => [valid_attributes[:overview], "A new overview"])
        end
      end

      context "with invalid parameters" do
        it "renders a response with 422 status (i.e. to display the 'edit' template)" do
          movie = Movie.create! valid_attributes
          patch movie_url(movie), params: {movie: invalid_attributes}
          expect(response).to have_http_status(:unprocessable_content)
        end
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        movie = FactoryBot.create(:movie)
        patch movie_url(movie), params: {movie: new_attributes}
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "GET /movies/:id/posters" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a successful response" do
        movie = FactoryBot.create(:movie)
        get posters_movie_url(movie)
        expect(response).to be_successful
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        movie = FactoryBot.create(:movie)
        get posters_movie_url(movie)
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "GET /movies/:id/backgrounds" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a successful response" do
        movie = FactoryBot.create(:movie)
        get backgrounds_movie_url(movie)
        expect(response).to be_successful
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        movie = FactoryBot.create(:movie)
        get backgrounds_movie_url(movie)
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "GET /movies/:id/logos" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a successful response" do
        movie = FactoryBot.create(:movie)
        get logos_movie_url(movie)
        expect(response).to be_successful
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        movie = FactoryBot.create(:movie)
        get logos_movie_url(movie)
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "GET /movies/:id/cast" do
    it "renders the cast and crew members" do
      movie = FactoryBot.create(:movie)
      FactoryBot.create(:cast_member, record: movie, person: FactoryBot.build(:person, translated_name: "John Doe"), character: "Bob")
      FactoryBot.create(:crew_member, record: movie, person: FactoryBot.build(:person, translated_name: "Charlie Doe"), job: FactoryBot.build(:job, department: "Art", name: "Painter"))
      get cast_movie_path(movie)
      assert_select "h4", text: "Cast"
      assert_select "h5", text: "John Doe"
      assert_select "p", text: "Bob"

      assert_select "h4", text: "Art"
      assert_select "h5", text: "Charlie Doe"
      assert_select "p", text: "Painter"
    end
  end

  describe "GET /movies/:id/poster" do
    context "when the movie has no poster" do
      it "returns the placeholder image" do
        movie = FactoryBot.create(:movie)
        get poster_movie_path(movie)
        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq "image/png"
      end
    end

    context "when the movie has a poster" do
      it "redirects to the poster url" do
        movie = FactoryBot.create(:movie, posters: [Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png")])
        poster = movie.poster(variant: :thumb)
        get poster_movie_path(movie)
        expect(response.content_type).to eq "text/html; charset=utf-8"
        expect(response).to redirect_to url_for(poster)
      end
    end
  end

  it_behaves_like "a model with history actions" do
    let(:record) { FactoryBot.create(:movie, :with_release_date, date_for_release: Date.new(2026, 1, 1)) }

    def perform_add_to_history
      post add_to_history_movie_path(record), params: params
    end

    def perform_remove_from_history
      delete remove_from_history_movie_path(record)
    end

    def mark_as_not_released
      record.releases.destroy_all
    end
  end

  it_behaves_like "stackable actions" do
    let(:item) { FactoryBot.create(:movie) }

    def perform_add_to_stack
      params = {stack_id:}
      post add_to_stack_movie_path(item), params: params
    end

    def perform_create_and_add_to_stack
      params = {stack_name:}
      post create_and_add_to_stack_movie_path(item), params: params
    end

    def perform_remove_from_stack
      params = {stack_id:}
      delete remove_from_stack_movie_path(item), params: params
    end

    def perform_load_more_top_stacks(format: :html)
      get load_more_top_stacks_movie_path(item, format: format)
    end

    def perform_add_to_watchlist
      post add_to_watchlist_movie_path(item)
    end

    def perform_remove_from_watchlist
      delete remove_from_watchlist_movie_path(item)
    end
  end

  it_behaves_like "a model with collection actions" do
    let(:record) { FactoryBot.create(:movie, :with_release_date) }
  end

  it_behaves_like "a model with rating actions" do
    let(:record) { FactoryBot.create(:movie, :with_release_date) }
  end

  it_behaves_like "a media page with a rating summary", 2 do
    let(:record) { FactoryBot.create(:movie, :with_release_date) }
  end

  it_behaves_like "public catalog changes", :movie do
    let(:changes_path) { changes_movie_path(record) }
  end
end
