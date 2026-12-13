class NotificationsMailer < ApplicationMailer
  rescue_from ActiveJob::DeserializationError do |error|
    raise error unless error.cause.is_a?(ActiveRecord::RecordNotFound)
  end

  def activity(notification)
    ActiveRecord::Associations::Preloader.new(records: [notification], associations: [:recipient, :actor]).call
    @recipient = notification.recipient
    return unless @recipient&.email_notifications?

    @actor_name = notification.actor&.username || "Someone"
    @action = NotificationsHelper::ACTIONS.fetch(notification.kind)

    mail to: @recipient.email_address, subject: "New Stakkd notification"
  end
end
