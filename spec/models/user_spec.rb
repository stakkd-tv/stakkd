require "rails_helper"

RSpec.describe User, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  describe "associations" do
    it { should have_many(:collection_items).dependent(:destroy) }
    it { should have_many(:collection_formats).dependent(:destroy) }
    it { should belong_to(:banned_by).class_name("User").optional(true) }
    it { should have_many(:sessions).dependent(:destroy) }
    it { should have_many(:confirmation_tokens).dependent(:destroy) }
    it { should have_many(:history_items).dependent(:delete_all) }
    it { should have_many(:stacks).dependent(:destroy) }
    it { should have_many(:ratings).dependent(:delete_all) }
    it { should have_many(:uploaded_images).class_name("ActiveStorage::Blob").with_foreign_key(:uploaded_by_id).inverse_of(:uploaded_by).dependent(:nullify) }
    it { should have_many(:reactions).dependent(:delete_all) }
    it { should have_many(:notifications).with_foreign_key(:recipient_id).inverse_of(:recipient).dependent(:delete_all) }
    it { should have_many(:comments) }
    it { should have_one(:admin_access).dependent(:destroy) }
    it { should have_one(:watchlist) }
    it { should have_one_attached(:profile_picture) }
    it { should have_one_attached(:background) }
  end

  describe "dependent reactions" do
    it "removes an account's reactions when Rails destroys it" do
      user = FactoryBot.create(:user)
      author = FactoryBot.create(:user)
      comment = FactoryBot.create(:franchise).comments.create!(user: author, body: "A comment")
      reaction = user.reactions.create!(reactable: comment, kind: :like)

      expect { user.destroy! }.to change { Reaction.exists?(reaction.id) }.from(true).to(false)
      expect(Comment.exists?(comment.id)).to be true
    end
  end

  describe "dependent collection records" do
    it "destroys a user's collection and custom formats, retaining common formats" do
      user = FactoryBot.create(:user)
      movie = FactoryBot.create(:movie, :with_release_date)
      CollectionFormat::COMMON_NAMES.each { |name| FactoryBot.create(:collection_format, :common, name:) }
      manager = Manage::Collection.new(user)
      manager.add!(movie, formats: ["VHS", "Digital"])
      user.destroy!
      expect(CollectionItem.where(user_id: user.id)).to be_empty
      expect(CollectionFormat.where(user_id: user.id)).to be_empty
      expect(CollectionFormat.common.count).to eq(4)
    end
  end

  describe "validations" do
    subject { User.create(email_address: "test@example.com", username: "Obi", password: "hello") }
    it { should have_secure_password }
    it { should validate_uniqueness_of(:email_address).case_insensitive }
    it { should validate_uniqueness_of(:username).case_insensitive }
    it { should validate_presence_of(:username) }
    it { should_not validate_presence_of(:ban_reason) }
    it { should allow_value("john_doe", "USER123", "abc_123").for(:username) }
    it { should_not allow_value("john doe", "john-doe", "john@doe").for(:username) }
    it { should_not allow_value("me", "Me", "mE", "ME", "admin", "Admin", "ADMIN").for(:username) }

    context "when banned_at is present" do
      subject { FactoryBot.build(:user, banned_at: Time.current) }

      it { should validate_presence_of(:ban_reason) }
    end
  end

  describe "before_validation :normalize_email" do
    it "normalizes the email address" do
      user = User.new(email_address: "HELLO@THERE.COM", username: "hehe", password: "hehe")
      user.save!
      expect(user.reload.email_address).to eq "hello@there.com"
    end
  end

  describe "after_create :create_watchlist" do
    it "creates a watchlist for the user" do
      FactoryBot.create(:user)
      watchlist = Stack.last
      expect(watchlist.name).to eq "Watchlist"
      expect(watchlist.type).to eq "watchlist"
      expect(watchlist.sorting_method).to eq "position"
      expect(watchlist.sorting_direction).to eq "asc"
    end
  end

  describe "before_destroy :remove_authored_comments" do
    it "resolves reports on retained placeholders and removes reports on erased comments" do
      author = FactoryBot.create(:user)
      record = FactoryBot.create(:franchise)
      parent = record.comments.create!(user: author, body: "Parent")
      record.comments.create!(user: FactoryBot.create(:user), parent:, body: "Reply")
      leaf = record.comments.create!(user: author, body: "Leaf")
      retained = FactoryBot.create(:report, reportable: parent)
      removed = FactoryBot.create(:report, reportable: leaf)

      author.destroy!

      expect(retained.reload).to have_attributes(status: "resolved", automatically_resolved: true, reviewer_id: nil)
      expect(Report.exists?(removed.id)).to be false
    end

    it "erases authored comments, keeping only placeholders needed by surviving replies" do
      user = FactoryBot.create(:user)
      other_user = FactoryBot.create(:user)
      record = FactoryBot.create(:franchise)
      root = record.comments.create!(user:, body: "Root")
      middle = record.comments.create!(user:, parent: root, body: "Middle")
      survivor = record.comments.create!(user: other_user, parent: middle, body: "Survivor")
      abandoned = record.comments.create!(user:, body: "Abandoned root")
      record.comments.create!(user:, parent: abandoned, body: "Abandoned reply")
      record.comments.create!(user:, body: "Standalone")
      middle.remove!
      deleted_at = middle.reload.deleted_at

      user.destroy!

      expect(record.comments.reload).to contain_exactly(root, middle, survivor)
      expect(root.reload).to have_attributes(body: nil, user_id: nil, deleted?: true)
      expect(middle.reload).to have_attributes(body: nil, user_id: nil, deleted_at:)
      expect(survivor.reload).to have_attributes(body: "Survivor", user_id: other_user.id, parent_id: middle.id)
    end
  end

  describe "before_destroy :request_popularity_recalculation" do
    let(:user) { FactoryBot.create(:user) }
    let(:movie) { FactoryBot.create(:movie) }

    before do
      FactoryBot.create(:popularity_contribution, user:, item: movie)
      FactoryBot.create(:popularity_contribution, user:, item: movie, signal: "rating")
    end

    it "marks each affected title pending once before its contributions are deleted" do
      unaffected = FactoryBot.create(:movie)

      expect { user.destroy! }.to change { Popularity.find_by!(item: movie).requested_revision }.by(1)
        .and change { PopularityContribution.where(user:).count }.from(2).to(0)

      expect(Popularity.find_by!(item: unaffected).requested_revision).to eq(0)
    end

    it "rolls back invalidation and contribution deletion when account deletion rolls back" do
      User.transaction(requires_new: true) do
        user.destroy!
        raise ActiveRecord::Rollback
      end

      expect(User.exists?(user.id)).to be(true)
      expect(PopularityContribution.where(user:).count).to eq(2)
      expect(Popularity.find_by!(item: movie).requested_revision).to eq(0)
    end
  end

  describe ".confirmed" do
    it "only returns confirmed users" do
      user = FactoryBot.create(:user, :confirmed)
      FactoryBot.create(:user)
      expect(User.confirmed).to eq [user]
    end
  end

  describe ".stale" do
    it "returns users who have not confirmed within 30 days" do
      travel_to Time.current
      FactoryBot.create(:user, :confirmed)
      FactoryBot.create(:user)
      user1 = FactoryBot.create(:user, created_at: 31.days.ago)
      user2 = FactoryBot.create(:user, created_at: 30.days.ago)
      FactoryBot.create(:user, created_at: 29.days.ago)
      expect(User.stale).to contain_exactly(user1, user2)
    end
  end

  describe ".needing_confirmation_reminder" do
    it "returns users who have not confirmed within 20 days but does not return any older than 30 days" do
      travel_to Time.current
      FactoryBot.create(:user, :confirmed)
      FactoryBot.create(:user)
      FactoryBot.create(:user, created_at: 31.days.ago)
      FactoryBot.create(:user, created_at: 30.days.ago)
      user1 = FactoryBot.create(:user, created_at: 29.days.ago)
      user2 = FactoryBot.create(:user, created_at: 21.days.ago)
      FactoryBot.create(:user, created_at: 21.days.ago, confirmation_reminder_sent_at: Time.current)
      user3 = FactoryBot.create(:user, created_at: 20.days.ago)
      FactoryBot.create(:user, created_at: 19.days.ago)
      expect(User.needing_confirmation_reminder).to contain_exactly(user1, user2, user3)
    end
  end

  describe ".from_username" do
    it "returns the user with the given username" do
      user = FactoryBot.create(:user, username: "testuser")
      found = User.from_username("testuser")
      expect(found).to eq user
    end

    it "returns nil for a non-existent username" do
      found = User.from_username("nonexistent")
      expect(found).to be_nil
    end

    it "ignores case when searching by username" do
      user = FactoryBot.create(:user, username: "testuser")
      found = User.from_username("TESTUSER")
      expect(found).to eq user
    end
  end

  describe "#to_s" do
    it "returns the username" do
      user = FactoryBot.build(:user, username: "testuser")
      expect(user.to_s).to eq("testuser")
    end
  end

  describe "#slug" do
    it "returns the username" do
      user = FactoryBot.build(:user, username: "testuser")
      expect(user.slug).to eq("testuser")
    end
  end

  describe "#to_param" do
    it "returns the username" do
      user = FactoryBot.create(:user, username: "test")
      expect(user.to_param).to eq "test"
    end
  end

  describe "#avatar" do
    context "when the user has a profile picture" do
      it "returns the profile picture" do
        user = FactoryBot.create(:user, profile_picture: Rack::Test::UploadedFile.new(File.join(Rails.root, "spec", "support", "assets", "300x450.png"), "image/png"))
        expect(user.avatar).to be_a(ActiveStorage::Attached::One)
      end
    end

    context "when the user has no avatar" do
      it "returns a placeholder profile picture" do
        user = FactoryBot.create(:user)
        expect(user.avatar).to eq "user.png"
      end

      context "when use_fallback is false" do
        it "returns nil" do
          user = FactoryBot.create(:user)
          expect(user.avatar(use_fallback: false)).to be_nil
        end
      end
    end
  end

  describe "#hero" do
    context "when the user has a background" do
      it "returns the background" do
        user = FactoryBot.create(:user, background: Rack::Test::UploadedFile.new(File.join(Rails.root, "spec", "support", "assets", "300x450.png"), "image/png"))
        expect(user.hero).to be_a(ActiveStorage::Attached::One)
      end
    end

    context "when the user has no background" do
      it "returns a placeholder background" do
        user = FactoryBot.create(:user)
        expect(user.hero).to eq "16:9.png"
      end
    end
  end

  describe "#admin?" do
    let(:user) { FactoryBot.create(:user) }

    it "returns false without admin access" do
      expect(user.admin?).to be false
    end

    it "returns false for unsaved admin access" do
      user.build_admin_access
      expect(user.admin?).to be false
    end

    it "returns true for admins without permissions" do
      user.create_admin_access!
      expect(user.admin?).to be true
    end

    it "returns false after admin access is destroyed" do
      user.create_admin_access!.destroy!
      expect(user.admin?).to be false
    end
  end

  describe "#permitted?" do
    let(:user) { FactoryBot.create(:user) }

    it "returns false without admin access" do
      expect(user.permitted?(:manage_reports)).to be false
    end

    it "ignores permissions on unsaved admin access" do
      user.build_admin_access(permissions: ["manage_reports"])
      expect(user.permitted?(:manage_reports)).to be false
    end

    it "grants no permissions by default" do
      user.create_admin_access!
      expect(user.permitted?(:manage_users)).to be false
    end

    it "allows only granted permissions" do
      user.create_admin_access!(permissions: ["manage_reports"])
      expect(user.permitted?(:manage_reports)).to be true
      expect(user.permitted?(:manage_admins)).to be false
    end

    it "returns false after admin access is destroyed" do
      user.create_admin_access!(permissions: ["manage_reports"]).destroy!
      expect(user.permitted?(:manage_reports)).to be false
    end
  end

  describe "#promote_to_admin!" do
    let(:user) { FactoryBot.create(:user) }

    it "creates admin access without permissions by default" do
      user.promote_to_admin!
      expect(user).to be_admin
      expect(user.reload.admin_access.permissions).to be_empty
    end

    it "grants the initial permissions once" do
      user.promote_to_admin!(permissions: [:manage_users, "manage_reports", :manage_users])
      expect(user.reload.admin_access.permissions).to contain_exactly("manage_users", "manage_reports")
    end

    it "preserves existing access and adds any new permissions" do
      access = user.create_admin_access!(permissions: ["manage_reports"])
      user.promote_to_admin!
      user.promote_to_admin!(permissions: [:manage_users])

      expect(user.reload.admin_access).to eq(access)
      expect(user.admin_access.permissions).to contain_exactly("manage_reports", "manage_users")
    end

    it "does not create admin access when a permission is unknown" do
      expect { user.promote_to_admin!(permissions: [:manage_users, :unknown]) }.to raise_error(ArgumentError, /unknown/)
      expect(user.admin_access).to be_nil
      expect(user.reload).not_to be_admin
    end
  end

  describe "#demote_from_admin!" do
    let(:user) { FactoryBot.create(:user) }

    it "removes admin access and all permissions" do
      user.create_admin_access!(permissions: ["manage_reports"])
      user.demote_from_admin!

      expect(user.admin_access).to be_nil
      expect(user.reload).not_to be_admin
      expect(user.permitted?(:manage_reports)).to be false
    end

    it "does nothing for a regular user" do
      expect { user.demote_from_admin! }.not_to change { AdminAccess.count }
    end
  end

  describe "#confirmed?" do
    it "returns true for confirmed users" do
      user = FactoryBot.create(:user, :confirmed)
      expect(user.confirmed?).to be_truthy
    end

    it "returns false for unconfirmed users" do
      user = FactoryBot.create(:user)
      expect(user.confirmed?).to be_falsey
    end
  end

  describe "#ban!" do
    it "bans the user and sets the ban reason" do
      travel_to Time.current
      user = FactoryBot.create(:user)
      user.ban!(reason: "spam")
      expect(user.banned?).to be_truthy
      expect(user.ban_reason).to eq "spam"
      expect(user.banned_at).to eq Time.current
    end

    it "sets the banned_by relationship" do
      user = FactoryBot.create(:user)
      banned_by = FactoryBot.create(:user)
      user.ban!(reason: "spam", banned_by:)
      expect(user.banned_by).to eq banned_by
    end
  end

  describe "#banned?" do
    it "returns true for banned users" do
      user = FactoryBot.create(:user, banned_at: Time.current, ban_reason: "Test")
      expect(user.banned?).to be_truthy
    end

    it "returns false for banned users" do
      user = FactoryBot.create(:user, banned_at: nil)
      expect(user.banned?).to be_falsey
    end
  end

  describe "#active?" do
    it "returns true for confirmed, not banned users" do
      user = FactoryBot.create(:user, :confirmed)
      expect(user.active?).to be_truthy
    end

    it "returns false for unconfirmed, not banned users" do
      user = FactoryBot.create(:user)
      expect(user.active?).to be_falsey
    end

    it "returns false for confirmed, banned users" do
      user = FactoryBot.create(:user, :confirmed, banned_at: Time.current, ban_reason: "Test")
      expect(user.active?).to be_falsey
    end

    it "returns false for unconfirmed, banned users" do
      user = FactoryBot.create(:user, banned_at: Time.current, ban_reason: "Test")
      expect(user.active?).to be_falsey
    end
  end

  describe "#watchlist!" do
    context "when the user does not have a watchlist" do
      it "creates a new watchlist for the user" do
        user = FactoryBot.create(:user)
        user.watchlist.destroy # Should not happen in the real world
        expect(user.reload.watchlist).to be_nil
        user.watchlist!
        watchlist = Stack.last
        expect(user.reload.watchlist).to eq watchlist
      end
    end

    context "when the user has a watchlist" do
      it "returns the users watchlist" do
        user = FactoryBot.create(:user)
        watchlist = user.watchlist
        expect(user.watchlist!).to eq watchlist
      end
    end
  end

  describe "#watchlisted?" do
    let(:user) { FactoryBot.create(:user) }
    let(:watchlist) { user.watchlist }
    let(:item) { FactoryBot.create(:movie) }

    subject { user.watchlisted?(item) }

    context "when the user has watchlisted the item" do
      before do
        FactoryBot.create(:stack_item, stack: watchlist, item:)
      end

      it { should be_truthy }
    end

    context "when the user has not watchlisted the item" do
      it { should be_falsey }
    end
  end

  describe "#watchlisted_items_from" do
    let(:user) { FactoryBot.create(:user) }
    let(:watchlist) { user.watchlist }
    let(:movie) { FactoryBot.create(:movie) }
    let(:show) { FactoryBot.create(:show) }

    subject { user.watchlisted_items_from(items) }

    before do
      FactoryBot.create(:stack_item, stack: watchlist, item: movie)
    end

    context "with no items" do
      let(:items) { [] }

      it { should eq Set.new }
    end

    context "with items" do
      let(:items) { [movie, show] }

      it { should eq [movie].to_set }
    end
  end
end
