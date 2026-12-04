module Popularities
  # Treats show, season, and episode activity as interest in one show.
  class ShowContributions < TitleContributions
    def initialize(user_id:, show_id:)
      super(user_id:, item_type: "Show", item_id: show_id)
    end

    private

    def activity_for(records)
      seasons = Season.where(show_id: @item.fetch(:item_id)).select(:id)
      episodes = Episode.where(season_id: seasons).select(:id)

      super.or(records.where(item_type: "Season", item_id: seasons))
        .or(records.where(item_type: "Episode", item_id: episodes))
    end
  end
end
