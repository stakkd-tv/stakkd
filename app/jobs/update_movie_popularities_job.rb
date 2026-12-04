class UpdateMoviePopularitiesJob < UpdateTitlePopularitiesJob
  # Skip an extra run if one is already queued or running. Pending movies stay in the database.
  limits_concurrency key: "movie_popularity", on_conflict: :discard

  def perform = super(Movie)
end
