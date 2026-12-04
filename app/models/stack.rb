class Stack < ApplicationRecord
  include Slugify

  TYPES = [
    "standard",
    "watchlist",
    "collection"
  ]

  SORTING_METHODS = [
    "position",
    "added_at",
    "title",
    "release_date",
    "runtime",
    "popularity",
    "overall_rating"
  ]

  SORTING_DIRECTIONS = [
    "asc",
    "desc"
  ]

  ALLOWED_ITEM_TYPES = [
    "Movie",
    "Show",
    "Season",
    "Episode"
  ]

  # Associations
  belongs_to :user, optional: true
  has_many :stack_items, dependent: :delete_all

  # Callbacks
  around_destroy :update_popularity_after_stack_removal, prepend: true

  # Validations
  validates_presence_of :name
  validates_inclusion_of :type, in: TYPES
  validates_inclusion_of :sorting_method, in: SORTING_METHODS
  validates_inclusion_of :sorting_direction, in: SORTING_DIRECTIONS
  validates_length_of :description, maximum: 100

  # Scopes
  scope :official, -> { where(user_id: nil) }
  scope :standard, -> { where(type: "standard") }
  scope :visible_to, ->(user) {
    left_joins(:user).standard.where(
      "NOT stacks.private AND (users.id IS NULL OR NOT users.private) OR stacks.user_id = :user_id",
      user_id: user&.id
    )
  }

  def self.inheritance_column = nil

  def private?
    return false unless user # Official stacks are always public
    private || user.private
  end

  def add!(item, added_at: Time.current)
    with_stack_popularity_update(item.class.polymorphic_name, item.id) do
      StackItem.create!(stack: self, item:, added_at:)
    end
  end

  def remove_media!(item)
    stack_item = stack_items.find_by!(item:)
    remove_stack_item(stack_item)
  end

  def remove_stack_item(entry)
    with_stack_popularity_update(entry.item_type, entry.item_id) { entry.destroy }
  end

  def slug=(value)
    self.name_kebab = value
  end

  def to_s = name

  def official? = user_id.nil?

  private

  def with_stack_popularity_update(item_type, item_id)
    return yield if official? || !popularity_signal

    User.find(user_id).with_lock do
      source = Popularities::Source.for_item(item_type:, item_id:)
      contributions = Popularities::TitleContributions.for_source(source, user_id:)
      result = yield
      contributions.sync!(popularity_signal)
      result
    end
  end

  def update_popularity_after_stack_removal
    # Account deletion invalidates its contributions before destroying stacks.
    return yield if destroyed_by_association || official? || !popularity_signal

    User.find(user_id).with_lock do
      sources = stack_items.distinct.pluck(:item_type, :item_id).map do |item_type, item_id|
        Popularities::Source.for_item(item_type:, item_id:)
      end
      result = yield
      if destroyed?
        sources.uniq(&:title_key).each do |source|
          Popularities::TitleContributions.for_source(source, user_id:)
            .sync!(popularity_signal)
        end
      end
      result
    end
  end

  def popularity_signal
    Popularities::TitleContributions::STACK_TYPES.key(type)
  end

  def slug_source = name

  def _slug = name_kebab
end
