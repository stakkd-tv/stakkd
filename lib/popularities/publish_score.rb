module Popularities
  # Publishes a score and acknowledges the same revision in one transaction.
  class PublishScore
    def initialize(item)
      @item = item
    end

    def call(at: nil)
      popularity = Popularity.find_by(item: @item)
      return unless popularity

      revision = popularity.requested_revision
      # Choose the time after reading the revision so newer activity stays pending.
      at = (at || Time.current).to_time.floor(6)
      score = calculate_score(at:)

      publish(popularity.id, revision, score)
    end

    private

    def after_publish(_popularity)
    end

    def publish(id, revision, score)
      Popularity.transaction do
        popularity = Popularity.lock.find_by(id:)
        next unless popularity
        next if superseded?(popularity, revision, score.fetch(:calculated_at))

        # Use the revision read before calculation so any new request stays pending.
        popularity.update!(**score, processed_revision: revision)
        after_publish(popularity)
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
