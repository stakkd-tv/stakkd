module AttachmentExtension
  extend ActiveSupport::Concern

  included do
    # Associations
    has_many :reactions, as: :reactable

    # Callbacks
    after_destroy :remove_reactions
  end

  def gallery_image?
    Comment::RECORD_TYPES.include?(record_type) && record &&
      record.class.attachment_reflections.key?(name) &&
      record.class.available_galleries.include?(name.to_sym)
  end

  # Active Storage purges attachments with delete, bypassing destroy callbacks.
  def delete
    transaction do
      super
      remove_reactions
    end
    self
  end

  private

  def remove_reactions
    Reaction.where(reactable: self).delete_all
  end
end
