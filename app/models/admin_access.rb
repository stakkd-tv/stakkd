class AdminAccess < ApplicationRecord
  PERMISSIONS = %w[manage_reports manage_admins manage_users].freeze

  belongs_to :user

  validates :user_id, uniqueness: true
  validate :valid_permissions

  def permitted?(permission)
    name = permission.to_s
    PERMISSIONS.include?(name) && permissions.include?(name)
  end

  private

  def valid_permissions
    unless permissions.is_a?(Array)
      errors.add(:permissions, "must be an array")
      return
    end

    errors.add(:permissions, "contains unknown permissions") unless (permissions - PERMISSIONS).empty?
    errors.add(:permissions, "contains duplicates") if permissions.uniq != permissions
  end
end
