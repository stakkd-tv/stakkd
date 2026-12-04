class UpdateMoviePopularitiesJob < ApplicationJob
  queue_as :default

  # Skip an extra run if one is already queued or running. Pending movies stay in the database.
  limits_concurrency key: "movie_popularity", on_conflict: :discard

  BATCH_SIZE = 100

  def perform
    movies = Popularity.where(item_type: "Movie")
    movies.pending.or(movies.where(next_refresh_at: ..Time.current)).find_in_batches(batch_size: BATCH_SIZE) do |batch|
      Movie.where(id: batch.map(&:item_id)).each do |movie|
        # Report the failed movie's ID and continue. The next run can try that movie again.
        Rails.error.handle(context: {movie_id: movie.id}) do
          Popularities::PublishMovieScore.new(movie).call
        end
      end
    end
  end
end
