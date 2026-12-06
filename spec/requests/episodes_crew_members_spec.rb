require "rails_helper"

RSpec.describe "Episodes CrewMembers", type: :request do
  let(:episode) { FactoryBot.create(:episode) }
  let(:person) { FactoryBot.create(:person) }
  let(:job) { FactoryBot.create(:job) }
  let(:valid_attributes) {
    {
      person_id: person.id,
      job_id: job.id
    }
  }

  let(:invalid_attributes) {
    valid_attributes.merge({
      person_id: nil,
      job_id: nil
    })
  }

  describe "GET /shows/:show_id/seasons/:season_id/episodes/:episode_id/crew_members" do
    context "when user is not signed in" do
      it "redirects to the user sign in page" do
        get show_season_episode_crew_members_path(episode_id: episode, season_id: episode.season, show_id: episode.show)
        expect(response).to redirect_to new_session_path
      end
    end

    context "when user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a successful response" do
        get show_season_episode_crew_members_path(episode_id: episode, season_id: episode.season, show_id: episode.show)
        expect(response).to be_successful
      end
    end
  end

  describe "POST /shows/:show_id/seasons/:season_id/episodes/:episode_id/crew_members" do
    context "when user is not signed in" do
      it "redirects to the user sign in page" do
        post show_season_episode_crew_members_path(episode_id: episode, season_id: episode.season, show_id: episode.show), params: {crew_member: valid_attributes}
        expect(response).to redirect_to new_session_path
      end
    end

    context "when user is signed in" do
      let(:user) { FactoryBot.create(:user) }

      before do
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      context "with valid params" do
        it "records the signed-in contributor for the new crew member" do
          post show_season_episode_crew_members_path(episode_id: episode, season_id: episode.season, show_id: episode.show), params: {crew_member: valid_attributes}
          expect(response).to have_http_status(:redirect)

          crew_member = CrewMember.includes(:record, :person, :job).last
          version = PaperTrail::Version.find_by!(item: crew_member, event: "create")
          expect(version).to have_attributes(whodunnit: user.id.to_s,
            catalog_record_type: "Episode", catalog_record_id: episode.id)
          expect(version.changeset.fetch("job_id")).to eq([nil, valid_attributes.fetch(:job_id)])
        end

        it "creates an crew member" do
          post show_season_episode_crew_members_path(episode_id: episode, season_id: episode.season, show_id: episode.show), params: {crew_member: valid_attributes}
          crew_member = CrewMember.includes(:record, :person, :job).last
          expect(crew_member.record).to eq episode
          expect(crew_member.person).to eq person
          expect(crew_member.job).to eq job
        end

        it "redirects to the crew members index path" do
          post show_season_episode_crew_members_path(episode_id: episode, season_id: episode.season, show_id: episode.show), params: {crew_member: valid_attributes}
          expect(response).to redirect_to show_season_episode_crew_members_path(episode_id: episode, season_id: episode.season, show_id: episode.show)
        end
      end

      context "with invalid params" do
        it "does not create an crew member" do
          post show_season_episode_crew_members_path(episode_id: episode, season_id: episode.season, show_id: episode.show), params: {crew_member: invalid_attributes}
          expect(CrewMember.count).to eq 0
        end

        it "redirects to the crew members index path with a flash alert" do
          post show_season_episode_crew_members_path(episode_id: episode, season_id: episode.season, show_id: episode.show), params: {crew_member: invalid_attributes}
          expect(response).to redirect_to show_season_episode_crew_members_path(episode_id: episode, season_id: episode.season, show_id: episode.show)
          expect(flash[:alert]).to eq "Could not add that crew member."
        end
      end
    end
  end

  describe "PATCH /shows/:show_id/seasons/:season_id/episodes/:episode_id/crew_members/:id" do
    let(:new_person) { FactoryBot.create(:person) }
    let(:new_job) { FactoryBot.create(:job) }
    let(:new_attributes) {
      {
        person_id: new_person.id,
        job_id: new_job.id
      }
    }

    context "when user is not signed in" do
      it "redirects to the user sign in page" do
        crew_member = episode.crew_members.create!(valid_attributes)
        patch show_season_episode_crew_member_path(crew_member, episode_id: episode, season_id: episode.season, show_id: episode.show), params: {crew_member: new_attributes}
        expect(response).to redirect_to new_session_path
      end
    end

    context "when user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      context "with valid params" do
        it "updates the crew member" do
          crew_member = episode.crew_members.create!(valid_attributes)
          patch show_season_episode_crew_member_path(crew_member, episode_id: episode, season_id: episode.season, show_id: episode.show), params: {crew_member: new_attributes}
          crew_member.reload
          expect(crew_member.person).to eq new_person
          expect(crew_member.job).to eq new_job
        end

        it "renders json" do
          crew_member = episode.crew_members.create!(valid_attributes)
          patch show_season_episode_crew_member_path(crew_member, episode_id: episode, season_id: episode.season, show_id: episode.show), params: {crew_member: new_attributes}
          expect(response).to be_successful
          json = JSON.parse(response.body)
          expect(json).to eq({
            "success" => true
          })
        end
      end

      context "with invalid params" do
        it "does not update the crew member" do
          crew_member = episode.crew_members.create!(valid_attributes)
          patch show_season_episode_crew_member_path(crew_member, episode_id: episode, season_id: episode.season, show_id: episode.show), params: {crew_member: invalid_attributes}
          crew_member.reload
          expect(crew_member.person).to eq person
          expect(crew_member.job).to eq job
        end

        it "renders json with errors" do
          crew_member = episode.crew_members.create!(valid_attributes)
          patch show_season_episode_crew_member_path(crew_member, episode_id: episode, season_id: episode.season, show_id: episode.show), params: {crew_member: invalid_attributes}
          expect(response.status).to eq 422
          json = JSON.parse(response.body)
          expect(json).to eq({
            "success" => false,
            "errors" => [
              {"person" => ["Person must exist"]},
              {"job" => ["Job must exist"]}
            ]
          })
        end
      end
    end
  end

  describe "DELETE /shows/:show_id/seasons/:season_id/episodes/:episode_id/crew_members/:id" do
    context "when user is not signed in" do
      it "redirects to the user sign in page" do
        crew_member = episode.crew_members.create!(valid_attributes)
        delete show_season_episode_crew_member_path(crew_member, episode_id: episode, season_id: episode.season, show_id: episode.show)
        expect(response).to redirect_to new_session_path
      end
    end

    context "when user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "deletes the crew member" do
        crew_member = episode.crew_members.create!(valid_attributes)
        delete show_season_episode_crew_member_path(crew_member, episode_id: episode, season_id: episode.season, show_id: episode.show)
        expect(CrewMember.count).to eq 0
      end

      it "renders no content" do
        crew_member = episode.crew_members.create!(valid_attributes)
        delete show_season_episode_crew_member_path(crew_member, episode_id: episode, season_id: episode.season, show_id: episode.show)
        expect(response).to be_no_content
      end
    end
  end
end
