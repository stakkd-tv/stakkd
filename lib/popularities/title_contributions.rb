module Popularities
  # Keeps one popularity contribution per user, title, and kind of activity.
  # A rewatch or a new watchlist addition can update that contribution’s date.
  # Ratings, collection entries, and standard stack placements renew when the
  # user adds them again after removing the last supporting entry.
  #
  # Save or remove the activity first, then call sync! before releasing the
  # user's lock. This keeps the activity, its contribution, and the request
  # to recalculate the title's score in the same transaction.
  class TitleContributions
    STACK_TYPES = {watchlist: "watchlist", stack: "standard"}.freeze

    def self.for_source(source, user_id:)
      type, id = source.title_key
      if type == "Movie"
        MovieContributions.new(user_id:, movie_id: id)
      else
        ShowContributions.new(user_id:, show_id: id)
      end
    end

    def initialize(user_id:, item_type:, item_id:)
      @user_id = user_id
      @item = {item_type:, item_id:}
    end

    def sync!(*signals)
      changes = signals.count { |signal| sync_signal(signal) }
      Popularity.find_by!(@item).request_recalculation! if changes.positive?
    end

    private

    def sync_signal(signal)
      timestamp = activity_at(signal)
      contribution = PopularityContribution.find_or_initialize_by(**@item, user_id: @user_id, signal:)
      return false if contribution.new_record? && timestamp.nil?

      contribution.activity_at = contribution_time(contribution, signal, timestamp)
      contribution.active = timestamp.present?
      return false unless contribution.changed?

      contribution.save!
      true
    end

    def contribution_time(contribution, signal, timestamp)
      return contribution.activity_at unless timestamp
      return timestamp if !contribution.active? || contribution.new_record? || signal == :viewing

      # A new placement renews interest. Removing one of several placements
      # keeps the latest recorded timestamp while another placement remains.
      return [contribution.activity_at, timestamp].max if signal == :watchlist

      contribution.activity_at
    end

    def activity_at(signal)
      case signal
      when :viewing
        activity_for(HistoryItem.where(user_id: @user_id, consumed_at: ..Time.current)).maximum(:consumed_at)
      when :rating
        activity_for(Rating.where(user_id: @user_id)).minimum(:created_at)
      when :collection
        activity_for(CollectionItem.where(user_id: @user_id)).minimum(:created_at)
      when :watchlist
        stack_entries(signal).maximum(:created_at)
      when :stack
        stack_entries(signal).minimum(:created_at)
      else
        raise ArgumentError, "Unknown popularity signal: #{signal.inspect}"
      end
    end

    def stack_entries(signal)
      activity_for(StackItem.joins(:stack).where(stacks: {user_id: @user_id, type: STACK_TYPES.fetch(signal)}))
    end

    def activity_for(records)
      records.where(@item)
    end
  end
end
