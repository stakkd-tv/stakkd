class Episode < ApplicationRecord
  include HasImdb
  include HasGalleries
  include History
  include Routable
  include Stackable
  include Rateable
  include HasTrackedChanges
  include Commentable
  include Reportable

  audits_catalog_fields :number, :translated_name, :original_name, :overview, :original_air_date,
    :episode_type, :runtime, :production_code, :imdb_id, skip: [:season_id]

  TYPES = [
    STANDARD = "standard",
    MID_SEASON_FINALE = "mid-season finale",
    SEASON_FINALE = "season finale"
  ]

  # Associations
  belongs_to :season
  has_many :guest_stars, -> { order(position: :asc) }, as: :record, class_name: "CastMember", dependent: :destroy
  has_many :crew_members, as: :record, dependent: :destroy
  has_many :collection_items, as: :item, dependent: :destroy
  has_many :history_items, as: :item, dependent: :destroy
  has_one :show, through: :season
  has_galleries :backgrounds, :videos

  # Validations
  validates :translated_name, :original_name, presence: true
  validates :number, uniqueness: {scope: [:season_id]}
  validates :number, numericality: {greater_than_or_equal_to: 1}
  validates :episode_type, inclusion: {in: TYPES}
  validates :runtime, numericality: {greater_than_or_equal_to: 0}

  # Callbacks
  after_save :set_season_premiere_date, if: :seasons_first_episode?
  before_destroy :reset_season_premiere_date, if: :seasons_first_episode?

  # Scopes
  scope :ordered, -> { order(number: :asc) }
  scope :nested, ->(number) { where(number:) }
  scope :released, -> { where(original_air_date: ..Time.current) }

  def self.associations_to_load = [season: [:ordered_episodes, show: :seasons_without_specials]]

  def to_s = translated_name

  def to_param = number.to_s

  # TODO: If the episode is the last episode in the season, check if there is a next season and
  # if there is, get the first episode of that season as the next episode.
  def next_episode = @next_episode ||= season.episodes.where(number: number + 1).first

  # TODO: If the episode is the first episode in the season, check if there is a previous season and
  # if there is, get the last episode of that season as the previous episode.
  def previous_episode = @previous_episode ||= season.episodes.where(number: number - 1).first

  def ordered_related_records = [show, season, self]

  def directors = @directors ||= crew_members.includes(:job, :person).where(job: {name: Job::DIRECTOR})

  def writers = @writers ||= crew_members.includes(:job, :person).where(job: {name: Job::WRITER})

  def year = original_air_date&.year

  def seasons_first_episode? = season.ordered_episodes.first == self

  def tracking_items = [self]

  def history_release_date = original_air_date

  def history_status_items = [self, season, show]

  def released? = original_air_date && original_air_date <= Date.today

  # NOTE: This is for duck-typing with other media types
  def release_date = original_air_date

  TYPES.each do |type|
    define_method "#{type}?" do
      episode_type == type
    end
  end

  private

  def set_season_premiere_date
    season.update(premiere_date: original_air_date)
  end

  def reset_season_premiere_date
    season.update(premiere_date: nil)
  end
end
