module Popularities
  # Reads movie activity after each write. A watchlist entry cleared by history
  # still counts at its original date, so history syncs viewing on its own.
  class MovieContributions < TitleContributions
    def initialize(user_id:, movie_id:)
      super(user_id:, item_type: "Movie", item_id: movie_id)
    end

    private

    def activity_at(signal)
      case signal
      when :viewing
        HistoryItem.where(**@item, user_id: @user_id)
          .where(consumed_at: ..Time.current).maximum(:consumed_at)
      when :rating
        Rating.where(**@item, user_id: @user_id).minimum(:created_at)
      when :collection
        CollectionItem.where(**@item, user_id: @user_id).minimum(:created_at)
      when :watchlist, :stack
        StackItem.where(@item).joins(:stack)
          .where(stacks: {user_id: @user_id, type: STACK_TYPES.fetch(signal)}).minimum(:created_at)
      else
        raise ArgumentError, "Unknown popularity signal: #{signal.inspect}"
      end
    end
  end
end
