class Season < ApplicationRecord
  include HasGalleries
  include History
  include Routable
  include Stackable
  include Rateable
  include HasTrackedChanges
  include Commentable
  include Reportable

  audits_catalog_fields :number, :translated_name, :original_name, :overview, :premiere_date,
    skip: [:show_id, :show_translated_title]

  # Associations
  belongs_to :show
  has_many :season_regulars, -> { order(position: :asc) }, as: :record, class_name: "CastMember", dependent: :destroy
  has_many :episodes, dependent: :destroy
  has_many :ordered_episodes, -> { ordered }, class_name: "Episode"
  has_galleries :posters, :videos

  # Validations
  validates :translated_name, :original_name, presence: true
  validates :number, uniqueness: {scope: [:show_id]}
  validates :number, numericality: {greater_than_or_equal_to: 0}

  # Callbacks
  before_validation :denormalize_show_translated_title, on: :create
  after_save :set_show_premiere_date

  # Scopes
  scope :without_specials, -> { where.not(number: 0).ordered }
  scope :ordered, -> { order(number: :asc) }
  scope :nested, ->(number) { where(number:) }

  def self.associations_to_load = [:show, :ordered_episodes]

  def to_param = number.to_s

  def specials? = number.zero?

  def ordered_related_records = [show, self]

  def to_s = "#{show_translated_title} - Season #{number}"

  def runtime = episodes.sum(:runtime)

  def next_season = @next_season ||= show.seasons.where(number: number + 1).first

  def previous_season = @previous_season ||= show.seasons.where(number: number - 1).first

  def year = premiere_date&.year

  def latest_episode_number = episodes.maximum(:number) || 0

  def tracking_items = episodes.released

  def history_status_items = [self, show, *episodes]

  def released? = premiere_date && premiere_date <= Date.today

  # NOTE: For duck typing with other media types
  def release_date = premiere_date

  private

  def set_show_premiere_date
    return if number == 0

    first_non_special_number =
      Season.where(show_id: show_id)
        .where.not(number: 0)
        .minimum(:number)

    if first_non_special_number == number
      show.update(premiere_date: premiere_date)
    end
  end

  def denormalize_show_translated_title
    self.show_translated_title = show&.translated_title
  end
end
