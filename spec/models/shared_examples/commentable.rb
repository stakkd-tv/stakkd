RSpec.shared_examples_for "a commentable model" do |factory|
  let(:discussed_record) { FactoryBot.create(factory) }
  let(:destroy_discussed_record) { -> { discussed_record.destroy! } }

  describe "associations" do
    it { should have_many(:comments).inverse_of(:record) }
  end

  describe "#discussion_comments" do
    it "returns the first page of top-level comments newest first" do
      author = FactoryBot.create(:user)
      first = discussed_record.comments.create!(user: author, body: "First")
      last = discussed_record.comments.create!(user: author, body: "Last")
      discussed_record.comments.create!(user: author, parent: last, body: "Reply")

      comments = discussed_record.discussion_comments

      expect(comments.to_a).to eq([last, first])
      expect(comments.current_page).to eq(1)
      expect(comments.per_page).to eq(20)
    end
  end

  describe "before_destroy :remove_discussion" do
    it "permanently removes the discussion, including replies and deleted placeholders" do
      author = FactoryBot.create(:user)
      other_author = FactoryBot.create(:user)
      root = discussed_record.comments.create!(user: author, body: "Root")
      reply = discussed_record.comments.create!(user: other_author, parent: root, body: "Reply")
      unrelated_record = FactoryBot.create(factory)
      unrelated = unrelated_record.comments.create!(user: author, body: "Unrelated")
      root.remove!
      removed_reaction = reply.reactions.create!(user: author, kind: :like)
      surviving_reaction = unrelated.reactions.create!(user: author, kind: :heart)

      destroy_discussed_record.call

      expect(Comment.where(id: [root.id, reply.id])).to be_empty
      expect(Comment.exists?(unrelated.id)).to be true
      expect(Reaction.exists?(removed_reaction.id)).to be false
      expect(Reaction.exists?(surviving_reaction.id)).to be true
    end
  end
end
