require "rails_helper"
require_relative "shared_examples/reportable"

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

  it_behaves_like "a reportable model" do
    let(:reportable) { attachment }
  end

  describe "after_destroy :remove_reactions" do
    it "cleans up reactions on destroy" do
      reaction = attachment.reactions.create!(user:, kind: :like)

      expect { attachment.destroy! }.to change { Reaction.exists?(reaction.id) }.from(true).to(false)
    end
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

  [:delete, :purge, :purge_later].each do |operation|
    describe "##{operation}" do
      it "cleans up reactions" do
        reaction = attachment.reactions.create!(user:, kind: :like)

        expect { attachment.public_send(operation) }.to change { Reaction.exists?(reaction.id) }.from(true).to(false)
      end

      it "removes open and closed reports only for this attachment" do
        record.backgrounds.attach(attachment.blob)
        other = record.backgrounds.attachments.sole
        surviving = FactoryBot.create(:report, reportable: other)
        FactoryBot.create(:report, reportable: attachment)
        FactoryBot.create(:report, :resolved, reportable: attachment)

        attachment.public_send(operation)

        expect(Report.where(reportable: attachment)).to be_empty
        expect(Report.exists?(surviving.id)).to be true
      end
    end
  end

  describe "#detach" do
    it "cleans up reports on images added after the gallery was loaded" do
      attachment
      record.posters.attachments.load
      other_view = Franchise.find(record.id)
      other_view.posters.attach(Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"))
      added = other_view.posters.attachments.last
      report = FactoryBot.create(:report, reportable: added)

      record.posters.detach

      expect(described_class.exists?(added.id)).to be false
      expect(Report.exists?(report.id)).to be false
    end

    it "removes reports for all detached images and preserves other uses of the same blob" do
      first = attachment
      record.backgrounds.attach(first.blob)
      surviving = FactoryBot.create(:report, reportable: record.backgrounds.attachments.sole)
      record.posters.attach(Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"))
      second = record.posters.attachments.last
      FactoryBot.create(:report, reportable: first)
      FactoryBot.create(:report, :dismissed, reportable: second)

      record.posters.detach

      expect(Report.where(reportable: [first, second])).to be_empty
      expect(Report.exists?(surviving.id)).to be true
    end

    it "preserves reports when detachment rolls back" do
      report = FactoryBot.create(:report, reportable: attachment)

      described_class.transaction(requires_new: true) do
        record.posters.detach
        raise ActiveRecord::Rollback
      end

      expect(described_class.exists?(attachment.id)).to be true
      expect(Report.exists?(report.id)).to be true
    end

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
      expect { record.posters.detach }.not_to change { [Reaction.count, Report.count] }
    end
  end
end
