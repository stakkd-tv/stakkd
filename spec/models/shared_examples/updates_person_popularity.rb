RSpec.shared_examples "a credit that updates person popularity" do |factory|
  let(:owner) { FactoryBot.create(:person) }

  def person_popularity(person)
    Popularity.find_by!(item: person)
  end

  def create_eligible_credit(factory, person)
    attributes = {person:}
    attributes[:job] = FactoryBot.create(:job, name: "Director") if factory == :crew_member
    FactoryBot.create(factory, **attributes)
  end

  describe "after_save :request_popularity_after_credit_save" do
    it "marks an eligible credit's person pending on creation" do
      popularity = person_popularity(owner)
      expect { create_eligible_credit(factory, owner) }.to change { popularity.reload.requested_revision }.by(1)
    end

    it "marks both people pending when an eligible credit changes hands" do
      credit = create_eligible_credit(factory, owner)
      replacement = FactoryBot.create(:person)
      previous_popularity = person_popularity(owner)
      replacement_popularity = person_popularity(replacement)

      expect { credit.update!(person: replacement) }
        .to change { previous_popularity.reload.requested_revision }.by(1)
        .and change { replacement_popularity.reload.requested_revision }.by(1)
    end

    if factory == :cast_member
      it "ignores guest stars and edits to an eligible cast member's character" do
        popularity = person_popularity(owner)
        episode = FactoryBot.create(:episode)
        expect { FactoryBot.create(:cast_member, person: owner, record: episode) }
          .not_to change { popularity.reload.requested_revision }

        credit = create_eligible_credit(factory, owner)
        expect { credit.update!(character: "Another name") }.not_to change { popularity.reload.requested_revision }
      end
    else
      it "marks episode crew pending when they gain or lose an eligible role" do
        popularity = person_popularity(owner)
        credit = FactoryBot.create(:crew_member, record: FactoryBot.create(:episode), person: owner)
        director = FactoryBot.create(:job, name: "Director")
        expect(popularity.reload.requested_revision).to eq(0)

        expect { credit.update!(job: director) }.to change { popularity.reload.requested_revision }.by(1)
        expect { credit.update!(job: FactoryBot.create(:job)) }.to change { popularity.reload.requested_revision }.by(1)
      end
    end
  end

  describe "after_destroy :request_popularity_after_credit_removal" do
    it "marks a person pending after their last eligible credit is removed" do
      credit = create_eligible_credit(factory, owner)
      popularity = person_popularity(owner)

      expect { credit.destroy! }.to change { popularity.reload.requested_revision }.by(1)
    end
  end
end
