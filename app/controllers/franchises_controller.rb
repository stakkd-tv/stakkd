class FranchisesController < ApplicationController
  include CatalogChanges

  before_action :require_authentication, except: [:index, :show, :changes, :load_more_changes]
  before_action :set_franchise, except: [:index, :new, :create]

  def index
    @franchise_filter = ::Filters::Franchises.new(params)
    @franchises = @franchise_filter.filter.paginate(page: params[:page], per_page: ApplicationController::GLOBAL_PER_PAGE)
    @filter_params = @franchise_filter.to_params
  end

  def show
    @comments = @franchise.discussion_comments
    @gallery_presenter = Galleries::Presenter.new(@franchise)
    items = @franchise.franchise_items.map(&:record)
    @watch_statuses = Manage::History.new(current_user).statuses_for(items)
    @collection_statuses = Manage::Collection.new(current_user).statuses_for(items)
    @rating_scores = Manage::Ratings.new(current_user).scores_for(items)
    @watchlisted_items = current_user&.watchlisted_items_from(items) || []
  end

  def new
    @franchise = Franchise.new
  end

  def edit
  end

  def create
    @franchise = Franchise.new(franchise_params)

    if @franchise.save
      redirect_to edit_franchise_path(@franchise), notice: "Franchise was successfully created, you can now add items to it."
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @franchise.update(franchise_params)
      redirect_to @franchise, notice: "Franchise was successfully updated."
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

  private

  def franchise_params
    params.expect(franchise: [:original_title, :translated_title, :overview, :homepage])
  end

  def set_franchise
    @franchise = Franchise.includes(franchise_items: :record).from_slug(params.expect(:id))
  end

  def record = @franchise
end
