require "rails_helper"

RSpec.describe NotificationsHelper, type: :helper do
  let(:actor) { FactoryBot.create(:user, :confirmed) }
  let(:recipient) { FactoryBot.create(:user, :confirmed) }
  let(:record) { FactoryBot.create(:franchise) }
  let(:comment) { record.comments.create!(user: actor, body: "A comment") }

  describe "#unread_notifications?" do
    before { def helper.current_user = nil }

    it "returns false for a signed-out visitor" do
      expect(helper.unread_notifications?).to be false
    end

    context "when signed in" do
      before { allow(helper).to receive(:current_user).and_return(recipient) }

      it "memoizes a positive result for the current render" do
        notification = recipient.notifications.create!(actor:, source: comment, kind: "mention")

        expect(helper.unread_notifications?).to be true
        notification.update!(read_at: Time.current)
        expect(helper.unread_notifications?).to be true
      end

      it "ignores read entries and other users' entries and memoizes a negative result" do
        recipient.notifications.create!(actor:, source: comment, kind: "mention", read_at: Time.current)
        actor.notifications.create!(actor: recipient, source: comment, kind: "reaction")

        expect(helper.unread_notifications?).to be false
        recipient.notifications.create!(actor:, source: comment, kind: "reply")
        expect(helper.unread_notifications?).to be false
      end
    end
  end

  describe "#notification_discussion" do
    let(:comments) { Comment.where(id: comment.id).preload(:record).index_by(&:id) }

    it "finds the discussion for a comment source from the supplied comments" do
      notification = Notification.new(source: comment, kind: "reply")

      expect(helper.notification_discussion(notification, comments)).to eq(record)
    end

    it "finds the discussion for a reaction to a comment" do
      reaction = comment.reactions.create!(user: recipient, kind: :like)
      notification = Notification.new(source: reaction, kind: "reaction")

      expect(helper.notification_discussion(notification, comments)).to eq(record)
    end

    it "returns nil when the source or its live comment is unavailable" do
      notification = Notification.new(source: comment, kind: "mention")

      expect(helper.notification_discussion(notification, {})).to be_nil
      expect(helper.notification_discussion(Notification.new, comments)).to be_nil
    end

    it "returns nil for an image reaction" do
      record.posters.attach(Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"))
      reaction = recipient.reactions.create!(reactable: record.posters.attachments.last, kind: :like)

      expect(helper.notification_discussion(Notification.new(source: reaction), comments)).to be_nil
    end
  end
end
