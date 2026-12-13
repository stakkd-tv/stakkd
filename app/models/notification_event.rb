# Records that a recipient has already been notified about an action on a subject.
# The unique index on recipient, subject, and event key lets the notification
# writer claim the event once, even when writes race. It records the event and
# creates the corresponding Notification in the same transaction.
#
# Event rows have their own lifetime so they can suppress duplicates after read
# notifications are pruned. For example, removing and re-adding a reaction gives
# it a new Reaction ID. The event uses the comment as its subject and includes
# the reacting user's ID in the key, so the original event still matches.
class NotificationEvent < ApplicationRecord
  # Associations
  belongs_to :recipient, class_name: "User"
  belongs_to :subject, polymorphic: true

  # Validations
  validates :event_key, presence: true
end
