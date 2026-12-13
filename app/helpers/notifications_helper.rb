module NotificationsHelper
  ACTIONS = {
    "reply" => "replied to your comment",
    "reaction" => "reacted to your comment",
    "mention" => "mentioned you in a comment"
  }.freeze

  ICONS = {"reply" => "comment", "reaction" => "heart", "mention" => "at"}.freeze

  def unread_notifications?
    return @unread_notifications if defined?(@unread_notifications)

    @unread_notifications = current_user.present? && current_user.notifications.where(read_at: nil).exists?
  end

  def notification_discussion(notification, comments)
    case (source = notification.source)
    when Comment then comments[source.id]&.record
    when Reaction
      comments[source.reactable_id]&.record if source.reactable_type == Comment.polymorphic_name
    end
  end
end
