class RatingChartPresenter
  include Rails.application.routes.url_helpers

  def initialize(record)
    @record = record
  end

  def item_name = @record.is_a?(Show) ? "Season" : "Episode"

  def title = "#{item_name} ratings"

  def rated? = points.any? { |point| point[:count].positive? }

  def points
    @points ||= items.with_rating_summary.map do |item|
      label = "#{item_name} #{item.number}"
      {
        number: item.number,
        title: [label, item.translated_name].uniq.join(" · "),
        average: item.average_rating&.to_f,
        count: item.ratings_count,
        path: item_path(item)
      }
    end
  end

  private

  def items
    if @record.is_a?(Show)
      @record.seasons.without_specials
    else
      # Chart coverage must not depend on the paginated episode list.
      @record.ordered_episodes
    end
  end

  def item_path(item)
    if @record.is_a?(Show)
      show_season_path(item, show_id: @record)
    else
      show_season_episode_path(item, season_id: @record, show_id: @record.show)
    end
  end
end
