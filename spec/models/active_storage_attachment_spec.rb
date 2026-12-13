require "rails_helper"

RSpec.describe ActiveStorage::Attachment, type: :model do
  let(:record) { FactoryBot.create(:franchise) }
  let(:user) { FactoryBot.create(:user) }
  let(:attachment) do
    record.posters.attach(Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"))
    record.posters.attachments.last
  end

  describe "associations" do
    it { should have_many(:reactions) }
  end

  describe "delegations" do
    it { should delegate_method(:dominant_colour).to(:blob) }
    it { should delegate_method(:filtered_colours).to(:blob) }
  end

  describe "#gallery_image?" do
    it "accepts an attachment in a catalogue gallery" do
      expect(attachment).to be_gallery_image
    end

    it "rejects an attachment outside a gallery" do
      user.profile_picture.attach(attachment.blob)

      expect(user.profile_picture.attachment).not_to be_gallery_image
    end

    it "rejects an attachment name that is not an image gallery on the owner" do
      expect(described_class.new(record:, name: "videos", blob: attachment.blob)).not_to be_gallery_image
    end

    it "rejects an attachment whose owner is missing" do
      orphan = described_class.new(record_type: record.class.polymorphic_name, record_id: -1, name: "posters")

      expect(orphan).not_to be_gallery_image
    end
  end

  describe "after_destroy :remove_reactions" do
    it "cleans up reactions on destroy" do
      reaction = attachment.reactions.create!(user:, kind: :like)

      expect { attachment.destroy! }.to change { Reaction.exists?(reaction.id) }.from(true).to(false)
    end
  end

  describe "#delete" do
    [:delete, :purge, :purge_later].each do |operation|
      it "cleans up reactions through #{operation}" do
        reaction = attachment.reactions.create!(user:, kind: :like)

        expect { attachment.public_send(operation) }.to change { Reaction.exists?(reaction.id) }.from(true).to(false)
      end
    end
  end

  describe "gallery detachment" do
    it "clears reactions only for the detached gallery and keeps its blobs" do
      poster = attachment
      record.backgrounds.attach(poster.blob)
      background = record.backgrounds.attachments.first
      removed = poster.reactions.create!(user:, kind: :like)
      surviving = background.reactions.create!(user:, kind: :dislike)

      record.posters.detach

      expect(record.posters).not_to be_attached
      expect(Reaction.exists?(removed.id)).to be false
      expect(Reaction.exists?(surviving.id)).to be true
      expect(ActiveStorage::Blob.exists?(poster.blob_id)).to be true
    end

    it "allows an empty gallery to be detached" do
      expect { record.posters.detach }.not_to change(Reaction, :count)
    end
  end
end
