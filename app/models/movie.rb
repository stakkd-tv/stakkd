class Movie < ApplicationRecord
  include Searchable
  include Slugify
  include HasImdb
  include HasGalleries
  include History
  include Routable
  include HasPopularity
  include Stackable
  include Rateable

  acts_as_taggable_on :keywords

  has_paper_trail on: [:create, :update, :destroy],
    only: [:original_title, :translated_title, :overview, :status, :runtime, :revenue,
      :budget, :homepage, :imdb_id, :country_id, :language_id, :release_date],
    skip: [:created_at, :updated_at, :title_kebab],
    meta: {
      catalog_record_type: "Movie",
      catalog_record_id: ->(movie) { movie.id },
      whodunnit: ->(_movie) { CatalogAudit::Attribution.actor }
    }

  STATUSES = [
    RUMORED = "rumored",
    PLANNED = "planned",
    IN_PRODUCTION = "in production",
    POST_PRODUCTION = "post production",
    RELEASED = "released",
    CANCELLED = "cancelled"
  ]

  searchable do
    attributes :original_title, :translated_title, :slug

    attribute :alternative_names do
      AlternativeName.where(record: self).map { it.name }.join(", ")
    end

    set_schema [
      {"name" => "original_title", "type" => "string"},
      {"name" => "translated_title", "type" => "string", "sort" => true},
      {"name" => "alternative_names", "type" => "string"},
      {"name" => "slug", "type" => "string"}
    ]
  end

  # Associations
  belongs_to :country
  belongs_to :language
  has_many :alternative_names, as: :record, dependent: :destroy
  has_many :cast_members, -> { order(position: :asc) }, as: :record, dependent: :destroy
  has_many :crew_members, as: :record, dependent: :destroy
  has_many :genre_assignments, as: :record, dependent: :destroy
  has_many :genres, -> { order(name: :asc) }, through: :genre_assignments
  has_many :company_assignments, as: :record, dependent: :destroy
  has_many :companies, through: :company_assignments
  has_many :releases, dependent: :destroy
  has_many :taglines, -> { order(position: :asc) }, as: :record, dependent: :destroy
  has_many :collection_items, as: :item, dependent: :destroy
  has_many :history_items, as: :item, dependent: :destroy
  has_one :franchise_item, as: :record, dependent: :destroy
  has_one :franchise, through: :franchise_item
  has_galleries :posters, :backgrounds, :logos, :videos
  # TODO: Acts as taggable on does not seem to support strict loading. Keep an eye on
  # https://github.com/mbleigh/acts-as-taggable-on/issues/1176 and update this if it
  # is ever fixed.
  has_many :taggings, as: :taggable, dependent: :destroy, class_name: "::ActsAsTaggableOn::Tagging", strict_loading: false
  has_many :base_tags, through: :taggings, source: :tag, class_name: "::ActsAsTaggableOn::Tag", strict_loading: false

  # Validations
  validates_presence_of :translated_title, :original_title, :runtime, :revenue, :budget
  validates_inclusion_of :status, in: STATUSES

  # Callbacks
  before_validation :denormalize_release_date

  def slug=(value)
    self.title_kebab = value
  end

  def to_s = translated_title

  def tagline = taglines.first&.tagline

  def release = @release ||= possible_releases_for_release_date.first

  def release_dates_for_country
    @release_dates_for_country ||= releases.includes(certification: :country).where(certification: {country:}).order(date: :asc)
  end

  def directors = @directors ||= crew_members.includes(:job, :person).where(job: {name: Job::DIRECTOR})

  def year = release_date&.year

  def tracking_items = [self]

  def history_release_date = release_date

  def history_status_items = [self]

  def released? = release_date && release_date <= Date.today

  private

  def denormalize_release_date
    @release = nil # Force the release to be recalculated
    self.release_date = release&.date
    franchise_item&.save
  end

  def possible_releases_for_release_date
    releases
      .includes(certification: :country)
      .where(certification: {country:}, type: [Release::THEATRICAL, Release::DIGITAL])
      .order(date: :asc)
      .in_order_of(:type, [Release::THEATRICAL, Release::DIGITAL], filter: false)
      .order(id: :asc)
  end

  def slug_source = translated_title

  def _slug = title_kebab
end
