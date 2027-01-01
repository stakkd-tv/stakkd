require "rails_helper"
require_relative "shared_examples/reportable"

RSpec.describe Comment, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  let(:record) { FactoryBot.create(:franchise) }
  let(:author) { FactoryBot.create(:user, :confirmed) }

  def post_comment(parent: nil)
    record.comments.create!(user: author, parent:, body: "**A comment**")
  end

  describe "associations" do
    it { should belong_to(:record).required }
    it { should belong_to(:user).optional }
    it { should belong_to(:parent).class_name("Comment").inverse_of(:replies).optional }
    it { should have_many(:replies).class_name("Comment").with_foreign_key(:parent_id).inverse_of(:parent) }
    it { should have_many(:reactions) }

    it "associates each reply with the discussion and its direct parent" do
      root = post_comment
      reply = post_comment(parent: root)
      grandchild = post_comment(parent: reply)

      expect(record.comments).to contain_exactly(root, reply, grandchild)
      expect(described_class.includes(:replies).find(root.id).replies).to contain_exactly(reply)
      expect(described_class.includes(:replies).find(reply.id).replies).to contain_exactly(grandchild)
    end
  end

  describe "validations" do
    it { should validate_presence_of(:user_id) }
    it { should validate_presence_of(:body) }
    it { should validate_length_of(:body).is_at_most(10_000) }
    it { should_not allow_value(" \n").for(:body) }
    it { should_not allow_value("User").for(:record_type) }

    context "when deleted" do
      subject { described_class.new(deleted_at: Time.current) }

      it { should validate_absence_of(:body) }
      it { should_not validate_presence_of(:user_id) }
    end

    it "rejects cross-record parents" do
      root = post_comment
      other_record = FactoryBot.create(:franchise)
      reply = other_record.comments.new(parent: root, user: author, body: "Hi")

      expect(reply).not_to be_valid
      expect(reply.errors[:parent]).to include("must belong to the same discussion")
    end

    it "rejects new replies to a deleted parent while allowing edits to existing replies" do
      root = post_comment
      reply = post_comment(parent: root)
      root.remove!
      new_reply = record.comments.new(parent: root, user: author, body: "Hi")

      expect(new_reply).not_to be_valid
      expect(new_reply.errors[:parent]).to include("has been deleted")
      expect(reply.update(body: "Edited reply")).to be true
      expect(post_comment(parent: reply)).to be_persisted
    end
  end

  it_behaves_like "a reportable model" do
    let(:reportable) { post_comment }
  end

  describe "before_create :lock_discussion_for_creation" do
    it "rejects creation when the author no longer exists" do
      comment = record.comments.new(user: author, body: "Hi")
      author.destroy!

      expect(comment.save(validate: false)).to be false
      expect(comment.errors.of_kind?(:user, :required)).to be true
    end

    it "rejects creation when the discussed record no longer exists" do
      comment = record.comments.new(user: author, body: "Hi")
      record.destroy!

      expect(comment.save(validate: false)).to be false
      expect(comment.errors.of_kind?(:record, :required)).to be true
    end

    it "rechecks the parent when the query cache still holds its live state" do
      root = post_comment
      post_comment(parent: root)
      reply = record.comments.new(parent: root, user: author, body: "Hi")
      described_class.cache do
        expect(reply).to be_valid

        # Keep the cached lookup intact, as a delete on another connection would.
        described_class.uncached(dirties: false) { root.remove! }

        expect(reply.save(validate: false)).to be false
        expect(reply.errors[:parent]).to include("has been deleted")
      end
    end

    it "rejects creation for unsupported record types" do
      comment = described_class.new(record: author, user: author, body: "Hi")

      expect(comment.save(validate: false)).to be false
      expect(comment.errors.of_kind?(:record, :required)).to be true
    end
  end

  describe "after_destroy :remove_reactions" do
    it "removes reactions when a comment is destroyed" do
      comment = post_comment
      reaction = comment.reactions.create!(user: author, kind: :like)

      expect { comment.destroy! }.to change { Reaction.exists?(reaction.id) }.from(true).to(false)
    end
  end

  describe ".top_level" do
    it "excludes replies and sorts newest first, breaking timestamp ties by ID" do
      first = post_comment
      tied = post_comment
      older = post_comment
      post_comment(parent: tied)
      tied.update_column(:created_at, first.created_at)
      older.update_column(:created_at, first.created_at - 1.day)

      expect(record.comments.top_level.to_a).to eq([tied, first, older])
    end
  end

  describe ".with_thread_context" do
    it "preloads authors, avatar attachments, and parent authors for rendering" do
      author.profile_picture.attach(Rack::Test::UploadedFile.new("spec/support/assets/400x400.png", "image/png"))
      root = post_comment
      reply = post_comment(parent: root)
      loaded_reply = described_class.with_thread_context.find(reply.id)

      expect(loaded_reply.association(:user)).to be_loaded
      expect(loaded_reply.user.association(:profile_picture_attachment)).to be_loaded
      expect(loaded_reply.user.profile_picture.attachment.association(:blob)).to be_loaded
      expect(loaded_reply.association(:parent)).to be_loaded
      expect(loaded_reply.parent.association(:user)).to be_loaded
      expect(loaded_reply.parent.user).to eq(author)
    end
  end

  describe "#has_replies?" do
    it "detects direct replies from the thread query without loading the reply collection" do
      root = post_comment
      reply = post_comment(parent: root)
      comments = described_class.with_thread_context.where(id: [root.id, reply.id]).index_by(&:id)

      expect(comments.fetch(root.id)).to have_replies
      expect(comments.fetch(reply.id)).not_to have_replies
      expect(comments.fetch(root.id).association(:replies)).not_to be_loaded
    end
  end

  describe "#deleted?" do
    it "returns false for a live comment" do
      expect(post_comment).not_to be_deleted
    end

    it "identifies a retained placeholder" do
      root = post_comment
      post_comment(parent: root)
      root.remove!

      expect(root.reload).to be_deleted
    end
  end

  describe "#edited?" do
    it "returns false for a new comment" do
      expect(post_comment).not_to be_edited
    end

    it "marks body edits without marking a comment when replies arrive" do
      root = post_comment

      travel 1.second do
        post_comment(parent: root)
        expect(root.reload).not_to be_edited

        root.update!(body: "Revised comment")
        expect(root).to be_edited
      end
    end

    it "returns false for a deleted comment even if the author edited it" do
      root = post_comment
      post_comment(parent: root)
      travel(1.second) { root.update!(body: "Revised comment") }
      root.remove!

      expect(root.reload).not_to be_edited
    end
  end

  describe "#mentions" do
    it "returns existing users once each in first-mention order and reflects body changes" do
      sam = FactoryBot.create(:user, username: "Sam_42")
      alex = FactoryBot.create(:user, username: "alex")
      comment = record.comments.create!(user: author, body: "**@ALEX** @missing @Sam_42 @alex `@ignored`")

      expect(comment.mentions).to eq([alex, sam])

      comment.update!(body: "@sam_42")
      expect(comment.reload.mentions).to eq([sam])

      post_comment(parent: comment)
      comment.remove!
      expect(comment.reload).to be_deleted
      expect(comment.mentions).to eq([])
    end
  end

  describe "#remove!" do
    it "automatically resolves only the deleted parent's open reports at deletion time" do
      root = post_comment
      reply = post_comment(parent: root)
      open_reports = FactoryBot.create_list(:report, 2, reportable: root)
      closed = FactoryBot.create(:report, :dismissed, reportable: root, internal_note: "Reviewed")
      resolved = FactoryBot.create(:report, :resolved, reportable: root)
      untouched = FactoryBot.create(:report, reportable: reply)
      original_decisions = [closed, resolved].map { |report| report.reload.attributes }

      freeze_time do
        root.remove!

        open_reports.each do |report|
          expect(report.reload).to have_attributes(status: "resolved", automatically_resolved: true,
            reviewed_at: Time.current, updated_at: Time.current, reviewer_id: nil)
        end
      end

      expect([closed, resolved].map { |report| report.reload.attributes }).to eq(original_decisions)
      expect(untouched.reload.status).to eq("open")
    end

    it "removes open and closed reports on a leaf and its pruned ancestors" do
      root = post_comment
      middle = post_comment(parent: root)
      leaf = post_comment(parent: middle)
      FactoryBot.create(:report, reportable: root)
      FactoryBot.create(:report, :dismissed, reportable: middle)
      FactoryBot.create(:report, reportable: leaf)
      root.remove!
      middle.remove!

      expect { leaf.remove! }.to change(Report, :count).by(-3)
    end

    it "rolls back both automatic resolution and permanent removal with the thread" do
      root = post_comment
      reply = post_comment(parent: root)
      parent_report = FactoryBot.create(:report, reportable: root)
      reply_report = FactoryBot.create(:report, reportable: reply)

      described_class.transaction(requires_new: true) do
        root.remove!
        reply.remove!
        raise ActiveRecord::Rollback
      end

      expect(root.reload).not_to be_deleted
      expect(parent_report.reload).to have_attributes(status: "open", reviewed_at: nil, automatically_resolved: false)
      expect(reply_report.reload.status).to eq("open")
    end

    it "erases the body of a comment with replies and retains the author" do
      root = post_comment
      reply = post_comment(parent: root)

      expect(root.remove!).to eq([])

      expect(root.reload).to have_attributes(body: nil, deleted?: true, user_id: author.id)
      expect(reply.reload.parent_id).to eq(root.id)
    end

    it "clears the author of an existing placeholder while preserving its deletion timestamp" do
      root = post_comment
      post_comment(parent: root)
      root.remove!
      deleted_at = root.reload.deleted_at

      travel 1.minute do
        expect(root.remove!(forget_author: true)).to eq([])
        expect(root.reload).to have_attributes(body: nil, user_id: nil, deleted_at:)
      end
    end

    it "prunes empty deleted ancestors while preserving branches with replies" do
      root = post_comment
      middle = post_comment(parent: root)
      leaf = post_comment(parent: middle)
      sibling = post_comment(parent: root)
      root.remove!
      middle.remove!

      expect(leaf.remove!).to eq([leaf, middle])

      expect(record.comments.reload).to contain_exactly(root, sibling)

      expect(sibling.remove!).to eq([sibling, root])
      expect(record.comments.reload).to be_empty
    end

    it "keeps a live parent when its last reply is removed" do
      root = post_comment
      reply = post_comment(parent: root)

      expect(reply.remove!).to eq([reply])

      expect(record.comments.reload).to contain_exactly(root)
    end

    it "can be retried after the comment or its record is gone" do
      comment = post_comment
      expect(comment.remove!).to eq([comment])

      expect(comment.remove!).to eq([])
      record.destroy!

      expect(comment.remove!).to eq([])
    end

    it "removes reactions from a placeholder and preserves reactions on replies" do
      root = post_comment
      reply = post_comment(parent: root)
      reaction = root.reactions.create!(user: author, kind: :heart)
      surviving = reply.reactions.create!(user: author, kind: :like)

      root.remove!

      expect(root.reload).to be_deleted
      expect(Reaction.exists?(reaction.id)).to be false
      expect(Reaction.exists?(surviving.id)).to be true
    end

    it "removes reactions when a leaf is deleted" do
      comment = post_comment
      reaction = comment.reactions.create!(user: author, kind: :like)

      expect { comment.remove! }.to change { Reaction.exists?(reaction.id) }.from(true).to(false)
    end
  end
end
