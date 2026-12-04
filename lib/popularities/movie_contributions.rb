module Popularities
  class MovieContributions < TitleContributions
    def initialize(user_id:, movie_id:)
      super(user_id:, item_type: "Movie", item_id: movie_id)
    end
  end
end
