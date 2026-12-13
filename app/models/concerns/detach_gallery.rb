# Active Storage detaches collections with delete_all, bypassing attachment callbacks.
module DetachGallery
  def detach
    ActiveStorage::Attachment.transaction do
      attachment_ids = attachments.pluck(:id)
      result = super
      remaining_ids = ActiveStorage::Attachment.where(id: attachment_ids).select(:id)
      Reaction.where(reactable_type: "ActiveStorage::Attachment", reactable_id: attachment_ids)
        .where.not(reactable_id: remaining_ids).delete_all
      result
    end
  end
end
