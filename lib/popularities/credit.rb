module Popularities
  class Credit < Data.define(:source, :kind, :job_name)
    def initialize(source:, kind:, job_name: nil)
      raise ArgumentError, "Credit kind must be cast or crew" unless %i[cast crew].include?(kind)

      super
    end

    def eligible?
      if kind == :cast
        # Season/show cast are regulars; episode cast are guest appearances.
        %w[Movie Show Season].include?(source.item_type)
      else
        %w[Movie Show Episode].include?(source.item_type) && Rules::CREW_JOBS.include?(job_name)
      end
    end
  end
end
