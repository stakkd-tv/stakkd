require "rails_helper"

RSpec.describe AdminAccess, type: :model do
  describe "associations" do
    it { should belong_to(:user).required }
  end

  describe "validations" do
    subject { FactoryBot.build(:admin_access) }

    it { should validate_uniqueness_of(:user_id) }
    it { should allow_value([], %w[manage_reports manage_admins manage_users]).for(:permissions) }
    it { should_not allow_value(nil).for(:permissions) }
    it { should_not allow_value(%w[manage_users unknown]).for(:permissions) }
    it { should_not allow_value(%w[manage_users manage_users]).for(:permissions) }
  end

  describe "#permissions" do
    it "defaults to no permissions" do
      expect(FactoryBot.create(:admin_access).reload.permissions).to eq([])
    end
  end

  describe "#permitted?" do
    it "accepts all supported permissions as strings or symbols" do
      access = FactoryBot.create(:admin_access, permissions: %i[manage_reports manage_admins manage_users]).reload

      expect(access.permitted?(:manage_reports)).to be true
      expect(access.permitted?("manage_admins")).to be true
      expect(access.permitted?(:manage_users)).to be true
    end

    it "denies unknown permissions even when present in the array" do
      access = FactoryBot.build(:admin_access, permissions: ["unknown"])
      expect(access.permitted?(:unknown)).to be false
    end
  end

  describe "#grant!" do
    let(:access) { FactoryBot.create(:admin_access, permissions: ["manage_reports"]) }

    it "adds multiple permissions while preserving existing ones" do
      access.grant!(:manage_users, "manage_admins")
      expect(access.reload.permissions).to contain_exactly("manage_reports", "manage_users", "manage_admins")
    end

    it "ignores duplicate and previously granted permissions" do
      access.grant!(:manage_reports, :manage_users, "manage_users")
      expect(access.reload.permissions).to contain_exactly("manage_reports", "manage_users")
    end

    it "preserves grants from another console session" do
      described_class.find(access.id).grant!(:manage_admins)
      access.grant!(:manage_users)
      expect(access.reload.permissions).to contain_exactly("manage_reports", "manage_admins", "manage_users")
    end

    it "rejects unknown permissions without applying any grants" do
      expect { access.grant!(:manage_users, :unknown) }.to raise_error(ArgumentError, /unknown/)
      expect(access.reload.permissions).to eq(["manage_reports"])
    end
  end

  describe "#revoke!" do
    let(:access) { FactoryBot.create(:admin_access, permissions: %w[manage_reports manage_users]) }

    it "removes only the specified permissions" do
      access.revoke!(:manage_users)
      expect(access.reload.permissions).to eq(["manage_reports"])
    end

    it "can remove all permissions without removing admin access" do
      access.revoke!("manage_reports", :manage_users)
      expect(access.reload.permissions).to be_empty
    end

    it "ignores permissions that are already absent" do
      expect { access.revoke!(:manage_admins) }.not_to change { access.reload.permissions }
    end

    it "rejects unknown permissions without applying any revocations" do
      expect { access.revoke!(:manage_reports, :unknown) }.to raise_error(ArgumentError, /unknown/)
      expect(access.reload.permissions).to contain_exactly("manage_reports", "manage_users")
    end
  end
end
