class Popularity < ApplicationRecord
  ITEM_TYPES = %w[Movie Show Person].freeze

  belongs_to :item, polymorphic: true

  validates :item_type, inclusion: {in: ITEM_TYPES}
  validates :item_id, uniqueness: {scope: :item_type}
end
