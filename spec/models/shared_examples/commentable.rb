RSpec.shared_examples_for "a commentable model" do |factory|
  let(:discussed_record) { FactoryBot.create(factory) }
  let(:destroy_discussed_record) { -> { discussed_record.destroy! } }

  describe "associations" do
    it { should have_many(:comments).inverse_of(:record) }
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

      destroy_discussed_record.call

      expect(Comment.where(id: [root.id, reply.id])).to be_empty
      expect(Comment.exists?(unrelated.id)).to be true
    end
  end
end
