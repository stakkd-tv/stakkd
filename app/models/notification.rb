class Notification < ApplicationRecord
  KINDS = %w[reply reaction mention].freeze

  # Associations
  belongs_to :recipient, class_name: "User", inverse_of: :notifications
  belongs_to :actor, class_name: "User", optional: true
  belongs_to :source, polymorphic: true, optional: true

  # Validations
  validates :source_type, :source_id, presence: true
  validates :kind, inclusion: {in: KINDS}

  after_create_commit :enqueue_email

  private

  def enqueue_email
    return unless User.exists?(id: recipient_id, email_notifications: true)

    NotificationsMailer.activity(self).deliver_later
  end
end
