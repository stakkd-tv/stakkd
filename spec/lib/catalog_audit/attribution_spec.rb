require "rails_helper"

RSpec.describe CatalogAudit::Attribution do
  describe ".actor" do
    it "returns System when no actor is set" do
      PaperTrail.request(whodunnit: nil) do
        expect(described_class.actor).to eq("system")
      end
    end

    it "returns the current PaperTrail actor" do
      PaperTrail.request(whodunnit: "42") do
        expect(described_class.actor).to eq("42")
      end
    end
  end

  describe ".with_actor" do
    it "sets the user ID for the block and restores the previous actor" do
      user = FactoryBot.create(:user)

      PaperTrail.request(whodunnit: "42") do
        actor = described_class.with_actor(user:) { PaperTrail.request.whodunnit }

        expect(actor).to eq(user.id.to_s)
        expect(PaperTrail.request.whodunnit).to eq("42")
      end
    end

    it "sets System without a user and restores the previous actor if the block raises" do
      PaperTrail.request(whodunnit: "42") do
        expect {
          described_class.with_actor do
            raise "Failed as #{PaperTrail.request.whodunnit}"
          end
        }.to raise_error(RuntimeError, "Failed as system")

        expect(PaperTrail.request.whodunnit).to eq("42")
      end
    end
  end
end
