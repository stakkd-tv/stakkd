class AdminAccess < ApplicationRecord
  PERMISSIONS = %w[manage_reports manage_admins manage_users].freeze

  belongs_to :user

  validates :user_id, uniqueness: true
  validate :valid_permissions

  def permitted?(permission)
    name = permission.to_s
    PERMISSIONS.include?(name) && permissions.include?(name)
  end

  def grant!(*permissions)
    names = permission_names(permissions)
    with_lock { update!(permissions: self.permissions | names) }
  end

  def revoke!(*permissions)
    names = permission_names(permissions)
    with_lock { update!(permissions: self.permissions - names) }
  end

  private

  def permission_names(permissions)
    names = permissions.map(&:to_s)
    unknown = names - PERMISSIONS
    raise ArgumentError, "Unknown permissions: #{unknown.join(", ")}" if unknown.any?

    names
  end

  def valid_permissions
    unless permissions.is_a?(Array)
      errors.add(:permissions, "must be an array")
      return
    end

    errors.add(:permissions, "contains unknown permissions") unless (permissions - PERMISSIONS).empty?
    errors.add(:permissions, "contains duplicates") if permissions.uniq != permissions
  end
end
