class MoviesController < ApplicationController
  include Actions::Collections
  include Actions::History
  include Actions::Ratings
  include Actions::Stacks
  include CatalogChanges

  before_action :require_authentication, except: [:index, :show, :cast, :poster, :load_more_top_stacks, :changes, :load_more_changes]
  before_action :set_movie, except: [:index, :new, :create]

  def index
    @movie_filter = ::Filters::Movies.new(params)
    @movies = @movie_filter.filter.paginate(page: params[:page], per_page: ApplicationController::GLOBAL_PER_PAGE)
    @filter_params = @movie_filter.to_params

    @tags = ActsAsTaggableOn::Tag
      .joins(:taggings)
      .where("taggings.context = ?", "keywords")
      .distinct
      .order(taggings_count: :desc)
      .limit(200)
  end

  def show
    @comments = @movie.discussion_comments
    @alternative_names = @movie.alternative_names.includes(:country).group_by(&:country)
    @gallery_presenter = Galleries::Presenter.new(@movie)
    @release_dates_for_country = @movie.release_dates_for_country
    @cast_members = CastMembers::Movie.new(@movie).cast_members
    @watch_status = @movie.status_for(current_user)
    @collection_status = Manage::Collection.new(current_user).status_for(@movie)
    @rating_scores = Manage::Ratings.new(current_user).scores_for([@movie])
    @stacks_with_previews, @stacks_next_page = @movie.stacks_with_previews(current_user:)
    @watchlisted = current_user&.watchlisted?(@movie) || false
  end

  def new
    @movie = Movie.new
  end

  def edit
  end

  def create
    @movie = Movie.new(movie_params)

    if @movie.save
      redirect_to edit_movie_path(@movie), notice: "Movie was successfully created."
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @movie.update(movie_params)
      redirect_to @movie, notice: "Movie was successfully updated."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def posters
  end

  def backgrounds
  end

  def logos
  end

  def cast
    @cast_members = CastMembers::Movie.new(@movie).cast_members
    @crew_members = @movie.crew_members.includes(:job, person: {images_attachments: :blob}).group_by { it.job.department }
  end

  def poster
    poster = @movie.poster(variant: :thumb)

    if poster.is_a?(String)
      path = Rails.root.join("app/assets/images", poster)
      return send_file path, disposition: :inline
    end

    redirect_to url_for(poster)
  end

  private

  def set_movie
    movies = Movie.includes(:country, :taglines, :videos, :keywords, :genres, :companies, :franchise)
    movies = movies.with_rating_summary if action_name == "show"
    @movie = movies.from_slug(params.expect(:id))
  end

  def record = @movie

  def movie_params
    params.expect(movie: [:language_id, :country_id, :original_title, :translated_title, :overview, :status, :runtime, :revenue, :budget, :homepage, :imdb_id])
  end
end
