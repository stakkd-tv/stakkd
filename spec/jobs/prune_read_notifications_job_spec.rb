require "rails_helper"

RSpec.describe PruneReadNotificationsJob, type: :job do
  include ActiveSupport::Testing::TimeHelpers

  let(:recipient) { FactoryBot.create(:user, email_notifications: false) }
  let(:actor) { FactoryBot.create(:user) }
  let(:record) { FactoryBot.create(:franchise) }

  describe "#perform" do
    it "prunes notifications read more than 14 days ago and retains recent reads and unread notifications" do
      freeze_time do
        comment = record.comments.create!(user: actor, body: "A comment")
        notifications = recipient.notifications
        attributes = {actor:, source: comment, kind: "mention", created_at: 30.days.ago}
        expired = notifications.create!(**attributes, read_at: 14.days.ago - 1.second)
        at_cutoff = notifications.create!(**attributes, read_at: 14.days.ago)
        recently_read = notifications.create!(**attributes, read_at: 1.day.ago)
        unread = notifications.create!(**attributes)

        described_class.perform_now

        expect(Notification.exists?(expired.id)).to be(false)
        expect(notifications.reload).to contain_exactly(at_cutoff, recently_read, unread)
      end
    end

    it "retains the event that prevents a pruned notification from being recreated" do
      comment = record.comments.create!(user: actor, body: "@#{recipient.username}")
      Notifications.notify_mentions(comment)
      recipient.notifications.sole.update!(read_at: 15.days.ago)

      described_class.perform_now

      expect { Notifications.notify_mentions(comment) }.not_to change(Notification, :count)
      expect(recipient.notifications.reload).to be_empty
    end
  end
end
