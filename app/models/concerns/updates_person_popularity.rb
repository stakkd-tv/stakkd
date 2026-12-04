module UpdatesPersonPopularity
  extend ActiveSupport::Concern

  included do
    after_save :request_popularity_after_credit_save
    after_destroy :request_popularity_after_credit_removal
  end

  private

  def request_popularity_after_credit_save
    fields = popularity_credit_fields
    return unless fields.any? { |field| saved_change_to_attribute?(field) }

    current = attributes.slice(*fields)
    previous = current.dup
    fields.each do |field|
      previous[field] = attribute_before_last_save(field) if saved_change_to_attribute?(field)
    end

    request_person_popularity(previous, current)
  end

  def request_popularity_after_credit_removal
    return if destroyed_by_association&.active_record == Person

    request_person_popularity(attributes.slice(*popularity_credit_fields))
  end

  def popularity_credit_fields
    fields = %w[person_id record_type record_id]
    fields << "job_id" if is_a?(CrewMember)
    fields
  end

  def request_person_popularity(*credits)
    kind = is_a?(CrewMember) ? :crew : :cast
    job_names = Job.where(id: credits.filter_map { |credit| credit["job_id"] }).pluck(:id, :name).to_h
    eligible = credits.uniq.select do |credit|
      credit["person_id"] && Popularities::Credit.eligible?(
        record_type: credit["record_type"], kind:, job_name: job_names[credit["job_id"]]
      )
    end
    return if eligible.empty?

    # Wait for any score publish for these titles before marking people pending.
    # A publisher that goes first may still see the old credits.
    titles = eligible.map do |credit|
      Popularities::Source.for_item(item_type: credit.fetch("record_type"), item_id: credit.fetch("record_id")).title_key
    end
    Popularity.lock_titles(titles.uniq)
    Popularity.request_recalculation_for_people(eligible.map { |credit| credit.fetch("person_id") }.uniq)
  end
end
