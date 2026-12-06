require "rails_helper"

RSpec.describe CatalogAudit::Contributors do
  describe "#name_for" do
    it "loads public and private contributors together and reuses their usernames across events" do
      movie = FactoryBot.create(:movie)
      public_user = FactoryBot.create(:user, username: "PublicContributor")
      private_user = FactoryBot.create(:user, username: "PrivateContributor", private: true)
      CatalogAudit::Attribution.with_actor(user: public_user) do
        movie.update!(overview: "First edit")
        movie.update!(overview: "Second edit")
      end
      CatalogAudit::Attribution.with_actor(user: private_user) { movie.update!(overview: "Third edit") }
      page = CatalogAudit::Timeline.for(movie)

      queries = []
      track_users = ->(_name, _start, _finish, _id, payload) do
        queries << payload[:sql] if payload[:sql].match?(/\ASELECT.+FROM "users"/i)
      end

      names = ActiveSupport::Notifications.subscribed(track_users, "sql.active_record") do
        contributors = described_class.new(page)
        page.map { |version| contributors.name_for(version) }
      end

      expect(names).to eq(["PrivateContributor", "PublicContributor", "PublicContributor", "System"])
      expect(queries.size).to eq(1)
    end

    it "displays Deleted user for a removed contributor and System for an automated change" do
      movie = FactoryBot.create(:movie)
      user = FactoryBot.create(:user)
      CatalogAudit::Attribution.with_actor(user:) { movie.update!(overview: "Edited by a user") }
      user.destroy!

      page = CatalogAudit::Timeline.for(movie)
      contributors = described_class.new(page)

      expect(page.map { |version| contributors.name_for(version) }).to eq(["Deleted user", "System"])
    end
  end
end
