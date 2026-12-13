require "rails_helper"

RSpec.describe NotificationsMailer, type: :mailer do
  let(:recipient) { FactoryBot.create(:user, :confirmed, email_notifications: true) }
  let(:actor) { FactoryBot.create(:user, :confirmed) }
  let(:record) { FactoryBot.create(:franchise) }
  let(:comment) { record.comments.create!(user: actor, body: "A comment") }

  {
    "reply" => "replied to your comment",
    "reaction" => "reacted to your comment",
    "mention" => "mentioned you in a comment"
  }.each do |kind, action|
    it "renders a #{kind} email in HTML and plain text" do
      notification = Notification.new(recipient:, actor:, kind:)
      email = described_class.activity(notification)

      expect(email.to).to eq([recipient.email_address])
      expect(email.subject).to eq("New Stakkd notification")
      [email.html_part, email.text_part].each do |part|
        expect(part.body.decoded).to include(
          "Hi #{recipient.username}! #{actor.username} #{action}.",
          notifications_url,
          user_settings_url
        )
      end
    end
  end

  it "delivers a queued notification to an opted-in recipient" do
    assert_emails(1) { Notification.create!(recipient:, actor:, source: comment, kind: "reply") }
    expect(ActionMailer::Base.deliveries.last.to).to eq([recipient.email_address])
  end

  it "skips delivery if the recipient turns emails off after the job was queued" do
    Notification.create!(recipient:, actor:, source: comment, kind: "reply")
    recipient.update!(email_notifications: false)

    assert_no_emails { perform_enqueued_jobs }
  end

  it "skips delivery if the notification is deleted after the job was queued" do
    notification = Notification.create!(recipient:, actor:, source: comment, kind: "reply")
    notification.destroy!

    assert_no_emails { perform_enqueued_jobs }
  end
end
