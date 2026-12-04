require "rails_helper"

RSpec.describe Popularities::CreditLookup do
  subject(:lookup) { described_class.new }

  let(:person) { FactoryBot.create(:person) }
  let(:movie) { FactoryBot.create(:movie) }
  let(:show) { FactoryBot.create(:show) }
  let(:season) { FactoryBot.create(:season, show:) }
  let(:episode) { FactoryBot.create(:episode, season:) }
  let(:director) { FactoryBot.create(:job, name: "Director") }
  let(:producer) { FactoryBot.create(:job, name: "Executive Producer") }

  describe "#title_keys_for" do
    it "returns one title per credited movie or show across eligible cast and crew roles" do
      FactoryBot.create(:cast_member, person:, record: movie)
      FactoryBot.create(:crew_member, person:, record: movie, job: director)
      FactoryBot.create(:cast_member, person:, record: show)
      FactoryBot.create(:cast_member, person:, record: season)
      FactoryBot.create(:crew_member, person:, record: episode, job: producer)

      expect(lookup.title_keys_for(person)).to contain_exactly(["Movie", movie.id], ["Show", show.id])
    end

    it "resolves season regulars and eligible episode crew to their parent shows" do
      regular = FactoryBot.create(:person)
      FactoryBot.create(:cast_member, person: regular, record: season)
      FactoryBot.create(:crew_member, person:, record: episode, job: director)

      expect(lookup.title_keys_for(regular)).to eq([["Show", show.id]])
      expect(lookup.title_keys_for(person)).to eq([["Show", show.id]])
    end

    it "excludes guest appearances, other crew roles, and other people's credits" do
      FactoryBot.create(:cast_member, person:, record: episode)
      FactoryBot.create(:crew_member, person:, record: movie, job: FactoryBot.create(:job))
      FactoryBot.create(:cast_member, record: movie)

      expect(lookup.title_keys_for(person)).to be_empty
    end
  end

  describe "#title_popularities_for" do
    it "returns score rows for the distinct eligible titles" do
      FactoryBot.create(:cast_member, person:, record: movie)
      FactoryBot.create(:crew_member, person:, record: movie, job: director)
      FactoryBot.create(:cast_member, person:, record: season)
      FactoryBot.create(:cast_member, person:, record: FactoryBot.create(:episode))

      expect(lookup.title_popularities_for(person).pluck(:item_type, :item_id))
        .to contain_exactly(["Movie", movie.id], ["Show", show.id])
    end
  end

  describe "#people_for" do
    it "finds movie cast and eligible crew once per person" do
      crew_only = FactoryBot.create(:person)
      FactoryBot.create(:cast_member, person:, record: movie)
      FactoryBot.create(:crew_member, person:, record: movie, job: director)
      FactoryBot.create(:crew_member, person: crew_only, record: movie, job: producer)
      FactoryBot.create(:crew_member, record: movie, job: FactoryBot.create(:job))
      FactoryBot.create(:cast_member, record: FactoryBot.create(:movie))

      expect(lookup.people_for(movie).pluck(:id)).to contain_exactly(person.id, crew_only.id)
    end

    it "finds eligible direct and descendant credits while excluding episode guest stars" do
      regular = FactoryBot.create(:cast_member, record: season)
      episode_crew = FactoryBot.create(:crew_member, record: episode, job: director)
      show_crew = FactoryBot.create(:crew_member, record: show, job: producer)
      FactoryBot.create(:cast_member, person:, record: show)
      FactoryBot.create(:cast_member, person:, record: season)
      FactoryBot.create(:cast_member, record: episode)
      FactoryBot.create(:crew_member, record: episode, job: FactoryBot.create(:job))
      FactoryBot.create(:cast_member, record: FactoryBot.create(:season))

      expect(lookup.people_for(show).pluck(:id)).to contain_exactly(
        person.id, regular.person_id, episode_crew.person_id, show_crew.person_id
      )
    end

    it "returns an empty relation once the last eligible credit is removed" do
      credit = FactoryBot.create(:cast_member, person:, record: movie)
      credit.destroy!

      expect(lookup.people_for(movie)).to be_empty
    end
  end
end
