module CatalogAudit
  class Contributors
    def initialize(versions)
      user_ids = versions.map(&:whodunnit).compact.uniq.grep(/\A[1-9]\d*\z/)
      @usernames = User.where(id: user_ids).pluck(:id, :username).to_h.transform_keys(&:to_s)
    end

    def name_for(version)
      actor = version.whodunnit
      return "System" if actor == Attribution::SYSTEM_ACTOR

      @usernames.fetch(actor, "Deleted user")
    end
  end
end
