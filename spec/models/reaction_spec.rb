require "rails_helper"

RSpec.describe Reaction, type: :model do
  let(:user) { FactoryBot.create(:user, :confirmed) }
  let(:record) { FactoryBot.create(:franchise) }
  let(:comment) { record.comments.create!(user:, body: "A comment") }

  def attach_poster
    record.posters.attach(Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"))
    record.posters.attachments.last
  end

  describe "associations" do
    it { should belong_to(:user).required }
    it { should belong_to(:reactable).optional }
  end

  describe "validations" do
    subject(:reaction) { described_class.new(user:, reactable: comment, kind: :like) }

    it { should validate_uniqueness_of(:user_id).scoped_to(:reactable_type, :reactable_id) }
    it { should validate_inclusion_of(:kind).in_array(described_class::KINDS) }

    it "rejects unsupported targets and missing targets" do
      expect(described_class.new(user:, reactable: record, kind: :like)).not_to be_valid
      expect(described_class.new(user:, reactable_type: "Comment", reactable_id: -1, kind: :like)).not_to be_valid
    end

    it "rejects reactions on deleted comments" do
      record.comments.create!(user:, parent: comment, body: "Reply")
      comment.remove!

      expect(reaction.tap { |entry| entry.reactable = comment.reload }).not_to be_valid
    end

    it "accepts likes and dislikes on gallery images and rejects other kinds" do
      attachment = attach_poster
      expect(described_class.new(user:, reactable: attachment, kind: :like)).to be_valid
      expect(described_class.new(user:, reactable: attachment, kind: :dislike)).to be_valid
      expect(described_class.new(user:, reactable: attachment, kind: :heart)).not_to be_valid
    end

    it "rejects an image outside a gallery" do
      user.profile_picture.attach(attach_poster.blob)
      expect(described_class.new(user:, reactable: user.profile_picture.attachment, kind: :like)).not_to be_valid
    end
  end

  describe ".eligible_target?" do
    it "accepts a live comment and a gallery attachment" do
      expect(described_class).to be_eligible_target(comment)
      expect(described_class).to be_eligible_target(attach_poster)
    end

    it "rejects deleted comments, non-gallery attachments, and other targets" do
      record.comments.create!(user:, parent: comment, body: "Reply")
      comment.remove!
      user.profile_picture.attach(attach_poster.blob)

      [comment.reload, user.profile_picture.attachment, record, nil].each do |target|
        expect(described_class).not_to be_eligible_target(target)
      end
    end
  end

  describe "before_save :lock_target" do
    it "saves a reaction when the actor and target still exist" do
      expect(described_class.create!(user:, reactable: comment, kind: :fire)).to be_persisted
    end

    it "rejects a cached comment that became a deleted placeholder" do
      record.comments.create!(user:, parent: comment, body: "Reply")
      reaction = described_class.new(user:, reactable: comment, kind: :like)
      comment.remove!

      expect(reaction.save).to be false
      expect(reaction.errors[:reactable]).to be_present
    end

    it "rejects an attachment that was removed after it was loaded" do
      attachment = attach_poster
      reaction = described_class.new(user:, reactable: attachment, kind: :like)
      record.posters.detach

      expect(reaction.save).to be false
      expect(reaction.errors[:reactable]).to be_present
    end

    it "rejects an actor that was deleted after it was loaded" do
      reaction = described_class.new(user:, reactable: attach_poster, kind: :like)
      User.find(user.id).destroy!

      expect(reaction.save).to be false
      expect(reaction.errors[:user]).to be_present
    end
  end

  describe "database constraints" do
    it "enforces one reaction per user and target at the database level" do
      reaction = described_class.create!(user:, reactable: comment, kind: :heart)
      expect do
        described_class.transaction(requires_new: true) do
          described_class.insert_all!([reaction.attributes.except("id").merge("kind" => "fire")])
        end
      end.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end
end
