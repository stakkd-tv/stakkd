require "rails_helper"

RSpec.describe Notifications do
  let(:actor) { FactoryBot.create(:user, :confirmed) }
  let(:recipient) { FactoryBot.create(:user, :confirmed) }
  let(:record) { FactoryBot.create(:franchise) }
  let(:parent) { record.comments.create!(user: recipient, body: "Parent comment") }

  describe ".comment_posted" do
    it "queues one email even when the reply mentions its recipient and the event is retried" do
      recipient.update!(email_notifications: true)
      reply = record.comments.create!(user: actor, parent:, body: "@#{recipient.username}")

      expect do
        described_class.comment_posted(reply)
        described_class.comment_posted(reply)
      end.to have_enqueued_job(MailDeliveryJob).once
    end

    it "gives a reply notification priority over a mention of the parent author" do
      mentioned = FactoryBot.create(:user)
      reply = record.comments.create!(
        user: actor, parent:, body: "@#{recipient.username} @#{mentioned.username} @#{actor.username}"
      )

      described_class.comment_posted(reply)

      expect(recipient.notifications.sole).to have_attributes(actor:, source: reply, kind: "reply")
      expect(mentioned.notifications.sole).to have_attributes(actor:, source: reply, kind: "mention")
      expect(actor.notifications).to be_empty
    end

    it "creates no notification for a top-level comment without mentions" do
      comment = record.comments.create!(user: actor, body: "Top-level comment")

      expect { described_class.comment_posted(comment) }.not_to change(Notification, :count)
    end
  end

  describe ".notify_mentions" do
    it "waits for the surrounding transaction to commit before recording the notification" do
      comment = record.comments.create!(user: actor, body: "@#{recipient.username}")

      expect do
        Comment.transaction do
          expect { described_class.notify_mentions(comment) }.not_to change(Notification, :count)
        end
      end.to change(Notification, :count).by(1)
    end

    it "does not record a notification when the surrounding transaction rolls back" do
      comment = record.comments.create!(user: actor, body: "@#{recipient.username}")

      expect do
        Comment.transaction do
          described_class.notify_mentions(comment)
          raise ActiveRecord::Rollback
        end
      end.not_to change(NotificationEvent, :count)
      expect(recipient.notifications).to be_empty
    end

    it "skips a recipient deleted before the deferred notification is recorded" do
      comment = record.comments.create!(user: actor, body: "@#{recipient.username}")

      expect do
        Comment.transaction do
          described_class.notify_mentions(comment)
          recipient.destroy!
        end
      end.not_to change(NotificationEvent, :count)
    end

    it "notifies only newly mentioned accounts and resolves case variants once" do
      previous = FactoryBot.create(:user)
      comment = record.comments.create!(
        user: actor, body: "@#{previous.username} @#{recipient.username} @#{recipient.username.upcase}"
      )

      described_class.notify_mentions(comment, previous_mentions: [previous])

      expect(recipient.notifications.sole).to have_attributes(actor:, source: comment, kind: "mention")
      expect(previous.notifications).to be_empty
    end

    it "suppresses a repeat after the original notification is pruned" do
      comment = record.comments.create!(user: actor, body: "@#{recipient.username}")
      described_class.notify_mentions(comment)
      recipient.notifications.delete_all

      expect { described_class.notify_mentions(comment) }.not_to change(Notification, :count)
    end
  end

  describe ".reaction_added" do
    it "notifies the author once per reacting user even if the reaction is recreated" do
      reaction = parent.reactions.create!(user: actor, kind: :like)
      described_class.reaction_added(reaction)

      expect(recipient.notifications.sole).to have_attributes(actor:, source: reaction, kind: "reaction")

      recipient.notifications.delete_all
      reaction.destroy!
      replacement = parent.reactions.create!(user: actor, kind: :heart)

      expect { described_class.reaction_added(replacement) }.not_to change(Notification, :count)

      another_actor = FactoryBot.create(:user, :confirmed)
      another_reaction = parent.reactions.create!(user: another_actor, kind: :like)
      described_class.reaction_added(another_reaction)

      expect(recipient.notifications.reload.sole).to have_attributes(actor: another_actor, source: another_reaction, kind: "reaction")
    end

    it "skips self-reactions and image votes" do
      self_reaction = parent.reactions.create!(user: recipient, kind: :like)
      record.posters.attach(Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"))
      image_vote = actor.reactions.create!(reactable: record.posters.attachments.last, kind: :like)

      expect do
        described_class.reaction_added(self_reaction)
        described_class.reaction_added(image_vote)
      end.not_to change(Notification, :count)
    end
  end
end
