module AttachmentExtension
  extend ActiveSupport::Concern
  include Reportable

  included do
    # Associations
    has_many :reactions, as: :reactable

    # Callbacks
    after_destroy :remove_reactions
  end

  def gallery_image?
    owner = record
    owner.is_a?(HasGalleries) && owner.class.attachment_reflections.key?(name) &&
      owner.class.available_galleries.include?(name.to_sym)
  end

  # Active Storage purges attachments with delete, bypassing destroy callbacks.
  def delete
    transaction do
      super
      remove_reactions
      remove_reports
    end
    self
  end

  private

  def remove_reactions
    Reaction.where(reactable: self).delete_all
  end
end
