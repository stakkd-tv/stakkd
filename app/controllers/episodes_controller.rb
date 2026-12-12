class EpisodesController < ApplicationController
  include Actions::Collections
  include Actions::History
  include Actions::Ratings
  include Actions::Stacks
  include CatalogChanges

  before_action :require_authentication, except: [:show, :cast, :load_more_top_stacks, :changes, :load_more_changes]
  before_action :set_show
  before_action :set_season
  before_action :set_episode, except: [:new, :create]

  def show
    @comments = @episode.discussion_comments
    @cast_members = CastMembers::Episode.new(@episode).cast_members
    @pagination = Pagination::Episodes.new(@episode, @season, @show)
    @watch_status = @episode.status_for(current_user)
    @collection_status = Manage::Collection.new(current_user).status_for(@episode)
    @rating_scores = Manage::Ratings.new(current_user).scores_for([@episode])
    @stacks_with_previews, @stacks_next_page = @episode.stacks_with_previews(current_user:)
    @watchlisted = current_user&.watchlisted?(@episode) || false
  end

  def new
    number = @season.latest_episode_number + 1
    @episode = @season.episodes.new(number:, translated_name: "Episode #{number}", original_name: "Episode #{number}")
  end

  def edit
  end

  def create
    @episode = @season.episodes.new(episode_params)

    if @episode.save
      redirect_to edit_show_season_episode_path(@episode, season_id: @season, show_id: @show), notice: "Episode was successfully created."
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @episode.update(episode_params)
      redirect_to show_season_episode_path(@episode, season_id: @season, show_id: @show), notice: "Episode was successfully updated."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def backgrounds
  end

  def cast
    @cast_members = CastMembers::Episode.new(@episode).cast_members
    @crew_members = @episode.crew_members.includes(:job, person: {images_attachments: :blob}).group_by { it.job.department }
  end

  private

  def set_show
    @show = Show.includes(:seasons_without_specials).from_slug(params.expect(:show_id))
  end

  def set_season
    @season = @show.seasons.find_by!(number: params.expect(:season_id))
  end

  def set_episode
    episodes = @season.episodes
    episodes = episodes.with_rating_summary if action_name == "show"
    @episode = episodes.find_by!(number: params.expect(:id))
  end

  def record = @episode

  def episode_params
    params.expect(episode: [:number, :translated_name, :original_name, :overview, :original_air_date, :episode_type, :runtime, :production_code, :imdb_id])
  end
end
