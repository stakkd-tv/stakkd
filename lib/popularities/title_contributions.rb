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

      if timestamp && (contribution.new_record? || !contribution.active? || %i[viewing watchlist].include?(signal))
        contribution.activity_at = timestamp
      end
      contribution.active = timestamp.present?
      return false unless contribution.changed?

      contribution.save!
      true
    end
  end
end
