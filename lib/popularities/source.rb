module Popularities
  # Identifies the record an action or credit belongs to and its scoring title.
  # For seasons and episodes, callers supply the parent show's ID.
  class Source < Data.define(:item_type, :item_id, :show_id)
    TITLE_TYPES = %w[Movie Show].freeze

    def self.for_item(item_type:, item_id:)
      # Activity rows already carry the type and ID. Resolve the parent ID
      # directly so callers can use this with strict-loaded records.
      show_id = case item_type
      when "Season"
        Season.where(id: item_id).pick(:show_id)
      when "Episode"
        Episode.joins(:season).where(id: item_id).pick("seasons.show_id")
      end

      new(item_type:, item_id:, show_id:)
    end

    def initialize(item_type:, item_id:, show_id: nil)
      unless %w[Movie Show Season Episode].include?(item_type)
        raise ArgumentError, "Unsupported popularity source: #{item_type}"
      end
      raise ArgumentError, "An item ID is required" if item_id.nil?
      if %w[Season Episode].include?(item_type) && show_id.nil?
        raise ArgumentError, "A parent show ID is required for #{item_type}"
      end

      super
    end

    def title_key
      TITLE_TYPES.include?(item_type) ? [item_type, item_id] : ["Show", show_id]
    end
  end
end
