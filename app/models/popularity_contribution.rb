class PopularityContribution < ApplicationRecord
  ITEM_TYPES = %w[Movie Show].freeze
  SIGNALS = Popularities::Rules::WEIGHTS.keys.map(&:to_s).freeze

  belongs_to :user
  belongs_to :item, polymorphic: true

  validates :item_type, inclusion: {in: ITEM_TYPES}
  validates :signal, inclusion: {in: SIGNALS}
  validates :activity_at, presence: true
  validates :item_id, uniqueness: {scope: [:user_id, :item_type, :signal]}
end
