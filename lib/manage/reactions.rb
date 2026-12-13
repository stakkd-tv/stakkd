module Manage
  class Reactions
    class InactiveUser < StandardError; end

    def initialize(user)
      @user = user
    end

    def summaries_for(targets)
      return {} if targets.empty?

      fields = [:reactable_type, :reactable_id, :kind]
      rows = Reaction.where(reactable: targets).group(*fields)
        .pluck(*fields, Arel.sql("COUNT(*)"), Arel.sql("BOOL_OR(user_id = ?)", @user&.id))

      summaries = targets.index_with { {counts: {}, selection: nil} }
      targets_by_key = targets.index_by { |target| [target.class.polymorphic_name, target.id] }
      rows.each do |type, id, kind, count, selected|
        summary = summaries.fetch(targets_by_key.fetch([type, id]))
        summary[:counts][kind] = count
        summary[:selection] = kind if selected
      end
      summaries
    end

    def set!(target, kind:)
      with_locked_target(target) do |reactions|
        reaction = reactions.first_or_initialize
        reaction.kind = kind
        added = reaction.new_record?
        reaction.save! if added || reaction.changed?
        Notifications.reaction_added(reaction) if added
        reaction
      end
    end

    def clear!(target)
      with_locked_target(target, &:delete_all)
    end

    private

    def with_locked_target(target)
      raise InactiveUser unless @user&.persisted?
      raise ActiveRecord::RecordNotFound unless target&.persisted? && Reaction::TARGETS.value?(target.class.polymorphic_name)

      # Serialize reaction writes while allowing notifications to reference this user.
      @user.with_lock("FOR NO KEY UPDATE") do
        raise InactiveUser unless @user.active?

        target.with_lock do
          raise ActiveRecord::RecordNotFound unless Reaction.eligible_target?(target)

          yield @user.reactions.where(reactable: target)
        end
      end
    end
  end
end
