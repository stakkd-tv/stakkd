class NotificationsMailerPreview < ActionMailer::Preview
  def reply
    activity("reply")
  end

  def reaction
    activity("reaction")
  end

  def mention
    activity("mention")
  end

  private

  def activity(kind)
    recipient = User.new(username: "sam", email_address: "sam@example.com", email_notifications: true)
    actor = User.new(username: "alex")
    NotificationsMailer.activity(Notification.new(recipient:, actor:, kind:))
  end
end
