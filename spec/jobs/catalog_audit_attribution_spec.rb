require "rails_helper"

RSpec.describe ApplicationJob do
  it "uses System attribution and restores the previous actor even when the job fails" do
    job_class = Class.new(described_class) do
      def perform
        raise "Job failed as #{PaperTrail.request.whodunnit}"
      end
    end
    stub_const("AuditAttributionProbeJob", job_class)

    PaperTrail.request(whodunnit: "42") do
      expect { job_class.perform_now }.to raise_error(RuntimeError, "Job failed as system")

      expect(PaperTrail.request.whodunnit).to eq("42")
    end
  end
end
