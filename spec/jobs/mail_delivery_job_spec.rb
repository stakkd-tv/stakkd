require "rails_helper"

RSpec.describe MailDeliveryJob, type: :job do
  include ActiveJob::TestHelper

  around do |example|
    original_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    example.run
  ensure
    clear_enqueued_jobs
    ActiveJob::Base.queue_adapter = original_adapter
  end

  describe "#perform" do
    it "delivers a confirmation after the token is serialized and reloaded by the queue" do
      user = FactoryBot.create(:user)
      token = user.confirmation_tokens.create!
      job = described_class.new("ConfirmationsMailer", "confirm", "deliver_now", args: [token])

      expect {
        ActiveJob::Base.execute(job.serialize)
      }.to change { ActionMailer::Base.deliveries.size }.by(1)

      email = ActionMailer::Base.deliveries.last
      expect(email.to).to eq([user.email_address])
      expect(email.text_part.decoded).to include(token.token)
    end

    it "retries temporary SMTP errors" do
      allow_any_instance_of(Mail::TestMailer).to receive(:deliver!).and_raise(Net::OpenTimeout)
      expect {
        described_class.perform_now("DeliveryChecksMailer", "check", "deliver_now", args: ["operator@example.com"])
      }.to have_enqueued_job(described_class)
    end

    it "surfaces authentication errors without storing messages locally" do
      allow_any_instance_of(Mail::TestMailer).to receive(:deliver!).and_raise(Net::SMTPAuthenticationError.new("535 Authentication failed"))
      expect(Instance::LocalDelivery).not_to receive(:new)
      expect {
        described_class.perform_now("DeliveryChecksMailer", "check", "deliver_now", args: ["operator@example.com"])
      }.to raise_error(Net::SMTPAuthenticationError)
      expect(enqueued_jobs).to be_empty
    end
  end
end
