module Popularities
  # Reads the catalogue credits in both directions. UNION counts a title or
  # person once even when several cast and crew records qualify.
  class CreditLookup
    def title_keys_for(person)
      Person.with_connection { |connection| connection.select_rows(eligible_title_sql(person)) }
    end

    def title_popularities_for(person)
      Popularity.where("(item_type, item_id) IN (#{eligible_title_sql(person)})")
    end

    def people_for(title)
      title_type = title.class.polymorphic_name
      cast = CastMember.where(record_type: title_type, record_id: title.id)
      crew = eligible_crew.where(record_type: title_type, record_id: title.id)
      credits = [cast, crew]

      if title_type == "Show"
        seasons = Season.where(show_id: title.id).select(:id)
        episodes = Episode.where(season_id: seasons).select(:id)
        credits << CastMember.where(record_type: "Season", record_id: seasons)
        credits << eligible_crew.where(record_type: "Episode", record_id: episodes)
      end

      Person.where("people.id IN (#{union(credits.map { |relation| relation.select(:person_id) })})")
    end

    private

    def eligible_title_sql(person)
      cast = CastMember.where(person:)
      crew = eligible_crew.where(person:)
      regulars = cast.where(record_type: "Season")
        .joins("INNER JOIN seasons ON seasons.id = cast_members.record_id")
      episode_crew = crew.where(record_type: "Episode")
        .joins("INNER JOIN episodes ON episodes.id = crew_members.record_id")
        .joins("INNER JOIN seasons ON seasons.id = episodes.season_id")

      # Use the same parent-show mapping as Source#title_key, in SQL.
      union([
        direct_titles(cast),
        direct_titles(crew),
        regulars.select("'Show' AS item_type", "seasons.show_id AS item_id"),
        episode_crew.select("'Show' AS item_type", "seasons.show_id AS item_id")
      ])
    end

    def direct_titles(credits)
      credits.where(record_type: Source::TITLE_TYPES).select(:record_type, :record_id)
    end

    def eligible_crew
      CrewMember.joins(:job).where(jobs: {name: Rules::CREW_JOBS})
    end

    def union(relations)
      relations.map(&:to_sql).join(" UNION ")
    end
  end
end
