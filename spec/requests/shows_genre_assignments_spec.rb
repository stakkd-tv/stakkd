require "rails_helper"

RSpec.describe "Shows GenreAssignments", type: :request do
  let(:show) { FactoryBot.create(:show) }
  let(:genre) { FactoryBot.create(:genre) }
  let(:valid_attributes) {
    {
      genre_id: genre.id
    }
  }

  let(:invalid_attributes) {
    valid_attributes.merge({
      genre_id: nil
    })
  }

  describe "GET /shows/:show_id/genre_assignments" do
    context "when user is not signed in" do
      it "redirects to the user sign in page" do
        get show_genre_assignments_path(show_id: show)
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
        get show_genre_assignments_path(show_id: show)
        expect(response).to be_successful
      end
    end
  end

  describe "POST /shows/:show_id/genre_assignments" do
    context "when user is not signed in" do
      it "redirects to the user sign in page" do
        post show_genre_assignments_path(show_id: show), params: {genre_assignment: valid_attributes}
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
        it "records the signed-in contributor for the new genre assignment" do
          post show_genre_assignments_path(show_id: show), params: {genre_assignment: valid_attributes}
          expect(response).to have_http_status(:redirect)

          genre_assignment = GenreAssignment.includes(:genre, :record).last
          version = PaperTrail::Version.find_by!(item: genre_assignment, event: "create")
          expect(version).to have_attributes(whodunnit: user.id.to_s,
            catalog_record_type: "Show", catalog_record_id: show.id)
          expect(version.changeset.fetch("genre_id")).to eq([nil, valid_attributes.fetch(:genre_id)])
        end

        it "creates an genre assignment" do
          post show_genre_assignments_path(show_id: show), params: {genre_assignment: valid_attributes}
          genre_assignment = GenreAssignment.includes(:genre, :record).last
          expect(genre_assignment.record).to eq show
          expect(genre_assignment.genre).to eq genre
        end

        it "redirects to the genre assignments index path" do
          post show_genre_assignments_path(show_id: show), params: {genre_assignment: valid_attributes}
          expect(response).to redirect_to show_genre_assignments_path(show_id: show)
        end
      end

      context "with invalid params" do
        it "does not create a genre assignment" do
          post show_genre_assignments_path(show_id: show), params: {genre_assignment: invalid_attributes}
          expect(GenreAssignment.count).to eq 0
        end

        it "redirects to the alternative names index path with a flash alert" do
          post show_genre_assignments_path(show_id: show), params: {genre_assignment: invalid_attributes}
          expect(response).to redirect_to show_genre_assignments_path(show_id: show)
          expect(flash[:alert]).to eq "Could not add genre. You must choose a genre from the dropdown and can't assign the same genre twice."
        end
      end
    end
  end

  describe "DELETE /shows/:show_id/genre_assignments/:id" do
    context "when user is not signed in" do
      it "redirects to the user sign in page" do
        genre_assignment = show.genre_assignments.create!(valid_attributes)
        delete show_genre_assignment_path(genre_assignment, show_id: show)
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

      it "deletes the genre assignment" do
        genre_assignment = show.genre_assignments.create!(valid_attributes)
        delete show_genre_assignment_path(genre_assignment, show_id: show)
        expect(GenreAssignment.count).to eq 0
      end

      it "renders no content" do
        genre_assignment = show.genre_assignments.create!(valid_attributes)
        delete show_genre_assignment_path(genre_assignment, show_id: show)
        expect(response).to be_no_content
      end
    end
  end
end
