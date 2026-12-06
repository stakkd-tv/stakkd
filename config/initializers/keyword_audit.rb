Rails.application.config.to_prepare do
  tagging = ActsAsTaggableOn::Tagging
  next if tagging.respond_to?(:paper_trail_options)

  # Only audit keyword additions and removals on movies and shows.
  # The keyword editor and tag-list saves both write through the gem's tagging model.
  tagging.has_paper_trail on: [:create, :destroy],
    if: ->(entry) { entry.context == "keywords" && %w[Movie Show].include?(entry.taggable_type) },
    only: [:tag_id],
    skip: [:created_at, :tagger_id, :tagger_type, :tenant],
    meta: {
      catalog_record_type: ->(entry) { entry.taggable_type },
      catalog_record_id: ->(entry) { entry.taggable_id },
      whodunnit: ->(_entry) { CatalogAudit::Attribution.actor },
      reference_labels: ->(entry) {
        {"tag_id" => ActsAsTaggableOn::Tag.where(id: entry.tag_id).pluck(:id, :name).to_h}
      }
    }
end
