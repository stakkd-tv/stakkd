class Release < ApplicationRecord
  include HasTrackedChanges

  TYPES = [
    PREMIERE = "Premiere",
    LIMITED_THEATRICAL = "Limited Theatrical",
    THEATRICAL = "Theatrical",
    DIGITAL = "Digital",
    PHYSICAL = "Physical",
    TV = "TV"
  ]

  # Associations
  belongs_to :movie
  belongs_to :certification
  has_one :country, through: :certification

  audits_catalog_fields :certification_id, :type, :note, :date, owner: :movie,
    references: {certification_id: [Certification, :code]}

  # Validations
  validates_presence_of :type, :date
  validates_inclusion_of :type, in: TYPES

  # Callbacks
  after_save :trigger_movie_update
  after_destroy :trigger_movie_update

  def self.inheritance_column = nil

  private

  def trigger_movie_update
    movie.save
  end
end
