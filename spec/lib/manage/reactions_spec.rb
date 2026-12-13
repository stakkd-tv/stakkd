require "rails_helper"

RSpec.describe Manage::Reactions do
  subject(:manager) { described_class.new(user) }

  let(:user) { FactoryBot.create(:user, :confirmed) }
  let(:other_user) { FactoryBot.create(:user, :confirmed) }
  let(:record) { FactoryBot.create(:franchise) }
  let(:comment) { record.comments.create!(user:, body: "Comment") }
  let(:reply) { record.comments.create!(user:, parent: comment, body: "Reply") }
  let(:image) do
    record.posters.attach(Rack::Test::UploadedFile.new("spec/support/assets/300x450.png", "image/png"))
    record.posters.attachments.last
  end

  describe "#summaries_for" do
    it "loads totals and the viewer's selections for mixed target types in one query" do
      manager.set!(comment, kind: :heart)
      described_class.new(other_user).set!(comment, kind: :heart)
      manager.set!(image, kind: :dislike)

      reaction_queries = []
      track_query = ->(*, payload) { reaction_queries << payload[:sql] if payload[:sql].include?('FROM "reactions"') }
      summaries = ActiveSupport::Notifications.subscribed(track_query, "sql.active_record") do
        manager.summaries_for([comment, image, reply])
      end

      expect(reaction_queries.size).to eq(1)
      expect(summaries).to eq(
        comment => {counts: {"heart" => 2}, selection: "heart"},
        image => {counts: {"dislike" => 1}, selection: "dislike"},
        reply => {counts: {}, selection: nil}
      )
    end

    it "returns totals without a viewer selection for signed-out readers" do
      manager.set!(comment, kind: :like)

      expect(described_class.new(nil).summaries_for([comment]))
        .to eq(comment => {counts: {"like" => 1}, selection: nil})
    end

    it "returns an empty result for an empty list" do
      expect(manager.summaries_for([])).to eq({})
    end
  end

  describe "#set!" do
    it "notifies the reply author only for the actor's first reaction" do
      actor_manager = described_class.new(other_user)
      reaction = actor_manager.set!(reply, kind: :like)

      expect(user.notifications.sole).to have_attributes(kind: "reaction", actor: other_user, source: reaction)

      expect do
        actor_manager.set!(reply, kind: :like)
        actor_manager.set!(reply, kind: :fire)
        actor_manager.clear!(reply)
        actor_manager.set!(reply, kind: :heart)
      end.not_to change(Notification, :count)
    end

    it "skips notifications for self-reactions and image votes" do
      expect do
        manager.set!(comment, kind: :like)
        manager.set!(image, kind: :like)
      end.not_to change(Notification, :count)
    end

    it "sets a reaction, replaces it in place, and leaves a repeated set unchanged" do
      reaction = manager.set!(reply, kind: :like)

      expect(manager.set!(reply, kind: :fire)).to eq(reaction)
      expect(reaction.reload.kind).to eq("fire")
      expect { manager.set!(reply, kind: :fire) }.not_to change { reaction.reload.updated_at }
      expect(user.reactions.where(reactable: reply).count).to eq(1)
    end

    it "preserves an image vote if the replacement kind is invalid" do
      reaction = manager.set!(image, kind: :like)

      expect { manager.set!(image, kind: :fire) }.to raise_error(ActiveRecord::RecordInvalid)
      expect(reaction.reload.kind).to eq("like")
    end

    it "rejects a missing, unconfirmed, or banned actor" do
      unconfirmed = FactoryBot.create(:user)
      banned = FactoryBot.create(:user, :confirmed)
      banned.ban!(reason: "Spam")

      [nil, unconfirmed, banned].each do |actor|
        expect { described_class.new(actor).set!(comment, kind: :like) }
          .to raise_error(described_class::InactiveUser)
      end
    end

    it "rejects an unsupported target or a target deleted since it was loaded" do
      stale_comment = comment
      Comment.find(stale_comment.id).remove!

      [record, stale_comment].each do |target|
        expect { manager.set!(target, kind: :like) }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end

    it "rejects a stale comment that has become a placeholder" do
      reply
      Comment.find(comment.id).remove!

      expect { manager.set!(comment, kind: :like) }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "#clear!" do
    it "clears only the actor's selection and allows repeated clears" do
      manager.set!(comment, kind: :like)
      surviving = described_class.new(other_user).set!(comment, kind: :heart)

      expect(manager.clear!(comment)).to eq(1)
      expect(manager.clear!(comment)).to eq(0)
      expect(Reaction.where(reactable: comment)).to contain_exactly(surviving)
    end

    it "rejects a stale attachment that has been detached" do
      detached_image = image
      record.posters.detach

      expect { manager.clear!(detached_image) }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end
end
