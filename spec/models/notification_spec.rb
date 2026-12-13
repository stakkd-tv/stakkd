require "rails_helper"

RSpec.describe Notification, type: :model do
  describe "associations" do
    it { should belong_to(:recipient).class_name("User").required }
    it { should belong_to(:actor).class_name("User").optional }
    it { should belong_to(:source).optional }
  end

  describe "validations" do
    it { should validate_presence_of(:source_type) }
    it { should validate_presence_of(:source_id) }
    it { should validate_inclusion_of(:kind).in_array(%w[reply reaction mention]) }
  end

  describe "after_create_commit :enqueue_email" do
    let(:recipient) { FactoryBot.create(:user, email_notifications: true) }
    let(:actor) { FactoryBot.create(:user) }
    let(:comment) { FactoryBot.create(:franchise).comments.create!(user: actor, body: "A mention") }
    let(:attributes) { {recipient:, actor:, source: comment, kind: "mention"} }

    it "queues one email when the notification commits" do
      expect do
        described_class.transaction do
          expect { described_class.create!(attributes) }.not_to have_enqueued_job(MailDeliveryJob)
        end
      end.to have_enqueued_job(MailDeliveryJob).once
    end

    it "keeps the notification without queuing email for an opted-out recipient" do
      recipient.update!(email_notifications: false)

      expect { described_class.create!(attributes) }.not_to have_enqueued_job(MailDeliveryJob)
      expect(recipient.notifications.sole).to have_attributes(source: comment, kind: "mention")
    end

    it "does not queue email for a rolled-back notification" do
      expect do
        described_class.transaction do
          described_class.create!(attributes)
          raise ActiveRecord::Rollback
        end
      end.not_to have_enqueued_job(MailDeliveryJob)
      expect(recipient.notifications.reload).to be_empty
    end

    it "keeps the notification and reports a Solid Queue enqueue failure" do
      error = SolidQueue::Job::EnqueueError.new("queue unavailable")
      allow(MailDeliveryJob.queue_adapter).to receive(:enqueue).with(instance_of(MailDeliveryJob)).and_raise(error)
      expect(Rails.error).to receive(:report).with(error, handled: true, context: {notification_id: kind_of(Integer)})

      notification = described_class.create!(attributes)

      expect(recipient.notifications.sole).to eq(notification)
    end
  end

  describe "source deletion" do
    it "keeps the notification and its source identity" do
      actor = FactoryBot.create(:user)
      recipient = FactoryBot.create(:user)
      comment = FactoryBot.create(:franchise).comments.create!(user: actor, body: "A mention")
      notification = described_class.create!(recipient:, actor:, source: comment, kind: "mention")

      comment.remove!

      expect(notification.reload.source).to be_nil
      expect(notification.source_type).to eq("Comment")
      expect(notification.source_id).to eq(comment.id)
    end
  end
end
