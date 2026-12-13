class PruneReadNotificationsJob < ApplicationJob
  queue_as :default

  def perform
    Notification.where(read_at: ...14.days.ago).delete_all
  end
end
