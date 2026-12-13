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
