module Popularities
  # A snapshot of evidence, not an Active Record model.
  # Viewing uses consumed_at; other signals use the start of their current contribution.
  # Inactive evidence preserves that timestamp but contributes no points.
  class Activity < Data.define(:source, :user_id, :signal, :activity_at, :active)
    def initialize(source:, user_id:, signal:, activity_at:, active: true)
      raise ArgumentError, "A user ID is required" if user_id.nil?
      raise ArgumentError, "Unknown popularity signal: #{signal}" unless Rules::WEIGHTS.key?(signal)
      raise ArgumentError, "Active must be true or false" unless [true, false].include?(active)
      if signal == :viewing && !%w[Movie Show Episode].include?(source.item_type)
        raise ArgumentError, "Viewing evidence must belong to a movie, show, or episode"
      end

      super
    end
  end
end
