class UpdatePeoplePopularitiesJob < UpdatePopularitiesJob
  # Skip extra runs while one is queued or running. Pending people stay in the database.
  limits_concurrency key: "people_popularity", on_conflict: :discard

  def perform
    super(Person, publisher: Popularities::PublishPersonScore, refresh_due: false)
  end
end
