class UpdateShowPopularitiesJob < UpdateTitlePopularitiesJob
  # Skip an extra run if one is already queued or running. Pending shows stay in the database.
  limits_concurrency key: "show_popularity", on_conflict: :discard

  def perform = super(Show)
end
