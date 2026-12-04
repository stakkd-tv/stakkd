module Popularities
  class PublishTitleScore
    def initialize(title)
      @title = title
    end

    def call(at: nil)
      item = {item_type: @title.class.polymorphic_name, item_id: @title.id}
      popularity = Popularity.find_by(item)
      return unless popularity

      revision = popularity.requested_revision
      # Choose the time after reading the revision so newer activity stays pending.
      at = (at || Time.current).to_time.floor(6)
      score = calculate_score(item, at:)

      publish(popularity.id, revision, score)
    end

    private

    def calculate_score(item, at:)
      source = Source.new(**item)
      cutoff = at - Rules::EXPIRY_DAYS * Rules::SECONDS_PER_DAY
      activities = PopularityContribution.where(**item, active: true, activity_at: cutoff..at)
        .pluck(:user_id, :signal, :activity_at)
        .map do |user_id, signal, activity_at|
          Activity.new(source:, user_id:, signal: signal.to_sym, activity_at:)
        end

      TitleScore.new(title: source, activities:, at:).calculate
    end

    def publish(id, revision, score)
      Popularity.transaction do
        popularity = Popularity.lock.find_by(id:)
        next unless popularity
        next if superseded?(popularity, revision, score.fetch(:calculated_at))

        # Use the revision read before calculation so any new request stays pending.
        next_refresh_at = score[:calculated_at] + 1.hour if score[:score].positive?
        popularity.update!(
          **score,
          processed_revision: revision,
          next_refresh_at:
        )
        if popularity.saved_change_to_score?
          people = CreditLookup.new.people_for(@title)
          Popularity.request_recalculation_for_people(people.select(:id))
        end
        popularity
      end
    end

    def superseded?(popularity, revision, at)
      return true if popularity.processed_revision > revision
      return false unless popularity.calculated_at

      popularity.calculated_at > at ||
        (popularity.calculated_at == at && popularity.processed_revision == revision)
    end
  end
end
