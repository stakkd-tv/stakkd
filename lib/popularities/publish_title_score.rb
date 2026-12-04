module Popularities
  class PublishTitleScore < PublishScore
    private

    def calculate_score(at:)
      item = {item_type: @item.class.polymorphic_name, item_id: @item.id}
      source = Source.new(**item)
      cutoff = at - Rules::EXPIRY_DAYS * Rules::SECONDS_PER_DAY
      activities = PopularityContribution.where(**item, active: true, activity_at: cutoff..at)
        .pluck(:user_id, :signal, :activity_at)
        .map do |user_id, signal, activity_at|
          Activity.new(source:, user_id:, signal: signal.to_sym, activity_at:)
        end

      score = TitleScore.new(title: source, activities:, at:).calculate
      score.merge(next_refresh_at: (at + 1.hour if score.fetch(:score).positive?))
    end

    def after_publish(popularity)
      return unless popularity.saved_change_to_score?

      people = CreditLookup.new.people_for(@item)
      Popularity.request_recalculation_for_people(people.select(:id))
    end
  end
end
