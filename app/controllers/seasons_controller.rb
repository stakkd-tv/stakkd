class SeasonsController < ApplicationController
  include Actions::Collections
  include Actions::History
  include Actions::Ratings
  include Actions::Stacks
  include CatalogChanges

  EPISODES_PER_PAGE = 20

  before_action :require_authentication, except: [:show, :cast, :load_more_top_stacks, :changes, :load_more_changes]
  before_action :set_show
  before_action :set_season, except: [:new, :create]

  def show
    @episodes = @season.ordered_episodes.with_attached_backgrounds.paginate(page: params[:page], per_page: EPISODES_PER_PAGE)
    @collection_statuses = Manage::Collection.new(current_user).statuses_for([@season, *@episodes])
    @rating_scores = Manage::Ratings.new(current_user).scores_for([@season, *@episodes])
    @episode_watch_statuses = Manage::History.new(current_user).statuses_for(@episodes)
    @watchlisted_episodes = current_user&.watchlisted_items_from(@episodes.to_a) || []
    return if request.format.turbo_stream?

    @comments = @season.discussion_comments
    @rating_chart = RatingChartPresenter.new(@season)
    @gallery_presenter = Galleries::Presenter.new(@season)
    @cast_members = CastMembers::Season.new(@season).cast_members
    @pagination = Pagination::Seasons.new(@season, @show)
    @watch_status = @season.status_for(current_user)
    @stacks_with_previews, @stacks_next_page = @season.stacks_with_previews(current_user:)
    @watchlisted = current_user&.watchlisted?(@season) || false
  end

  def new
    number = @show.latest_season_number + 1
    @season = Season.new(number:, translated_name: "Season #{number}", original_name: "Season #{number}")
  end

  def edit
  end

  def create
    render :new, status: :unprocessable_content if season_params[:number] == 0

    @season = @show.seasons.new(season_params)

    if @season.save
      redirect_to edit_show_season_path(@season, show_id: @show), notice: "Season was successfully created."
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @season.update(season_params)
      # Turbo preserves its stream Accept header across redirects; show also serves pagination streams.
      redirect_to show_season_path(@season, show_id: @show, format: :html), notice: "Season was successfully updated.", status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def posters
  end

  def cast
    @cast_members = CastMembers::Season.new(@season).cast_members
  end

  private

  def set_show
    @show = Show.includes(:ordered_seasons, :companies).from_slug(params.expect(:show_id))
  end

  def set_season
    seasons = @show.seasons
    seasons = seasons.with_rating_summary if action_name == "show" && !request.format.turbo_stream?
    @season = seasons.find_by!(number: params.expect(:id))
  end

  def record = @season

  def season_params
    params.expect(season: [:number, :translated_name, :original_name, :overview])
  end
end
