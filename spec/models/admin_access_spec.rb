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
end
