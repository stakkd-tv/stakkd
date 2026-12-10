require "rails_helper"

RSpec.describe DeliveryChecksMailer, type: :mailer do
  describe "#check" do
    it "sends an actual plain text diagnostic with the configured instance URL" do
      message = described_class.check("operator@example.com")
      expect { message.deliver_now }.to change { ActionMailer::Base.deliveries.size }.by(1)
      expect(message.to).to eq(["operator@example.com"])
      expect(message.body.decoded).to include(root_url)
      expect(message.mime_type).to eq("text/plain")
    end
  end
end
