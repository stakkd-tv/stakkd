module Popularities
  class Credit < Data.define(:source, :kind, :job_name)
    def self.eligible?(record_type:, kind:, job_name: nil)
      case kind
      when :cast
        # Season/show cast are regulars; episode cast are guest appearances.
        %w[Movie Show Season].include?(record_type)
      when :crew
        %w[Movie Show Episode].include?(record_type) && Rules::CREW_JOBS.include?(job_name)
      else
        false
      end
    end

    def initialize(source:, kind:, job_name: nil)
      raise ArgumentError, "Credit kind must be cast or crew" unless %i[cast crew].include?(kind)

      super
    end

    def eligible?
      self.class.eligible?(record_type: source.item_type, kind:, job_name:)
    end
  end
end
