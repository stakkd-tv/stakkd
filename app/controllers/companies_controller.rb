class CompaniesController < ApplicationController
  include CatalogChanges

  before_action :require_authentication, except: [:index, :show, :changes, :load_more_changes]
  before_action :set_company, only: [:show, :edit, :update, :logos, :changes, :load_more_changes]

  COMPANY_ASSIGNMENTS_PER_PAGE = 10

  def index
    companies_filter = ::Filters::Companies.new(params)
    @companies = companies_filter.filter.with_attached_logos.paginate(page: params[:page], per_page: ApplicationController::GLOBAL_PER_PAGE)
    @filter_params = companies_filter.to_params
  end

  def show
    @comments = @company.discussion_comments
    @gallery_presenter = Galleries::Presenter.new(@company)
    @company_assignments = @company.company_assignments.includes(:record).paginate(page: params[:page], per_page: COMPANY_ASSIGNMENTS_PER_PAGE)
  end

  def new
    @company = Company.new
  end

  def edit
  end

  def create
    @company = Company.new(company_params)

    if @company.save
      redirect_to edit_company_path(@company), notice: "Company was successfully created."
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @company.update(company_params)
      redirect_to @company, notice: "Company was successfully updated."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def logos
  end

  private

  def set_company
    @company = Company.from_slug(params.expect(:id))
  end

  def company_params
    params.expect(company: [:description, :homepage, :name, :country_id])
  end

  def record = @company
end
