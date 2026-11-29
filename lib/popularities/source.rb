module Popularities
  # Identifies the record an action or credit belongs to, without loading it.
  # For seasons and episodes, callers supply the parent show's ID.
  class Source < Data.define(:item_type, :item_id, :show_id)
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
      case item_type
      when "Movie", "Show" then [item_type, item_id]
      else ["Show", show_id]
      end
    end
  end
end
