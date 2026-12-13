module Notifications
  def self.comment_posted(comment)
    if comment.parent_id
      recipient_id = Comment.where(id: comment.parent_id).pick(:user_id)
      deliver_to(recipient_id, actor_id: comment.user_id, source: comment, subject: comment,
        kind: "reply", event_key: "comment_activity")
    end

    notify_mentions(comment)
  end

  def self.notify_mentions(comment, previous_mentions: [])
    (comment.mentions - previous_mentions).each do |recipient|
      deliver_to(recipient.id, actor_id: comment.user_id, source: comment, subject: comment,
        kind: "mention", event_key: "comment_activity")
    end
  end

  def self.reaction_added(reaction)
    return unless reaction.reactable_type == Comment.polymorphic_name

    comment = Comment.find_by(id: reaction.reactable_id)
    return unless comment

    deliver_to(comment.user_id, actor_id: reaction.user_id, source: reaction, subject: comment,
      kind: "reaction", event_key: "reaction:#{reaction.user_id}")
  end

  def self.deliver_to(recipient_id, actor_id:, source:, subject:, kind:, event_key:)
    return if recipient_id.nil? || recipient_id == actor_id

    # Account deletion locks users before discussions. Wait for the discussion
    # transaction to release its locks before taking any recipient locks.
    ActiveRecord.after_all_transactions_commit do
      Notification.transaction do
        user_ids = User.where(id: [recipient_id, actor_id]).order(:id).lock("FOR KEY SHARE").pluck(:id)
        next unless user_ids.include?(recipient_id)

        event = NotificationEvent.insert_all(
          [{recipient_id:, subject_type: subject.class.polymorphic_name, subject_id: subject.id, event_key:}],
          unique_by: [:recipient_id, :subject_type, :subject_id, :event_key]
        )
        next if event.rows.empty?

        Notification.create!(recipient_id:, actor_id: (actor_id if user_ids.include?(actor_id)), source:, kind:)
      end
    end
  end
  private_class_method :deliver_to
end
