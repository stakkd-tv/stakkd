module CatalogAudit
  module Attribution
    SYSTEM_ACTOR = "system".freeze

    def self.actor
      PaperTrail.request.whodunnit || SYSTEM_ACTOR
    end

    def self.with_actor(user: nil, &block)
      actor = user ? user.id.to_s : SYSTEM_ACTOR
      PaperTrail.request(whodunnit: actor, &block)
    end
  end
end
