class NotificationEvent < ApplicationRecord
  # Associations
  belongs_to :recipient, class_name: "User"
  belongs_to :subject, polymorphic: true

  # Validations
  validates :event_key, presence: true
end
