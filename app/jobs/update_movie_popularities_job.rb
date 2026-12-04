class UpdateMoviePopularitiesJob < ApplicationJob
  queue_as :default

  # Skip an extra run if one is already queued or running. Pending movies stay in the database.
  limits_concurrency key: "movie_popularity", on_conflict: :discard

  BATCH_SIZE = 100

  def perform
    due_at = Time.current
    movies = Popularity.where(item_type: "Movie")

    # Walk each index in order. Leave failed pending movies for the next run.
    publish_batches(movies.pending, cursor: [:item_type, :item_id])
    due = movies.where(next_refresh_at: ..due_at).where("requested_revision = processed_revision")
    publish_batches(due, cursor: [:next_refresh_at, :item_type, :item_id])
  end

  private

  def publish_batches(scope, cursor:)
    scope.find_in_batches(batch_size: BATCH_SIZE, cursor:) do |batch|
      Movie.where(id: batch.map(&:item_id)).each do |movie|
        # Report the failed movie's ID and continue. The next run can try that movie again.
        Rails.error.handle(context: {movie_id: movie.id}) do
          Popularities::PublishTitleScore.new(movie).call
        end
      end
    end
  end
end
