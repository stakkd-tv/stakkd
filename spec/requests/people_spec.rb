require "rails_helper"
require_relative "shared_examples/comments"
require_relative "shared_examples/catalog_changes"

RSpec.describe "People", type: :request do
  let(:valid_attributes) {
    {
      alias: "Alias",
      biography: "Amazing bio",
      dob: "01-01-2025",
      dod: "01-01-2026",
      gender: "male",
      imdb_id: "nm0000000",
      known_for: "acting",
      original_name: "OG name",
      translated_name: "Translated name"
    }
  }

  let(:invalid_attributes) {
    valid_attributes.merge({
      dob: "invalid",
      dod: "invalid",
      original_name: nil,
      translated_name: nil
    })
  }

  describe "GET /people" do
    it "renders a successful response" do
      get people_url
      expect(response).to be_successful
    end
  end

  describe "GET /people/:id" do
    it "renders a successful response" do
      person = FactoryBot.create(:person)
      get person_url(person)
      expect(response).to be_successful
    end

    it "assigns the credit type and possible tabs" do
      person = FactoryBot.create(:person)
      allow_any_instance_of(Credits).to receive(:as_cast_member).and_return([{year: nil, credits: {}}])
      allow_any_instance_of(Credits).to receive(:as_crew_member).and_return([{year: 2002, credits: {}}])
      get person_url(person)
      assert_select "a[href='?credit_type=cast'][data-active='true']", text: "Cast Credits" # Cast is auto selected
      assert_select "a[href='?credit_type=crew'][data-active='false']", text: "Crew Credits"
      assert_select "p.font-domine", text: "TBA"
      assert_select "p.font-domine", text: "2002", count: 0
    end

    context "with a valid credit type" do
      it "renders credits for given type" do
        person = FactoryBot.create(:person)
        allow_any_instance_of(Credits).to receive(:as_cast_member).and_return([{year: nil, credits: {}}])
        allow_any_instance_of(Credits).to receive(:as_crew_member).and_return([{year: 2002, credits: {}}])
        get person_url(person, credit_type: "crew")
        assert_select "a[href='?credit_type=cast'][data-active='false']", text: "Cast Credits"
        assert_select "a[href='?credit_type=crew'][data-active='true']", text: "Crew Credits" # Crew is auto selected
        assert_select "p.font-domine", text: "TBA", count: 0
        assert_select "p.font-domine", text: "2002"
      end
    end

    context "with an invalid credit type" do
      it "defaults to first valid credit type" do
        person = FactoryBot.create(:person)
        allow_any_instance_of(Credits).to receive(:as_cast_member).and_return([{year: nil, credits: {}}])
        allow_any_instance_of(Credits).to receive(:as_crew_member).and_return([{year: 2002, credits: {}}])
        get person_url(person)
        assert_select "a[href='?credit_type=cast'][data-active='true']", text: "Cast Credits" # Cast is auto selected
        assert_select "a[href='?credit_type=crew'][data-active='false']", text: "Crew Credits"
        assert_select "p.font-domine", text: "TBA"
        assert_select "p.font-domine", text: "2002", count: 0
      end
    end

    it_behaves_like "a record discussion request", :person do
      let(:discussion_path) { person_path(discussed_record) }
    end
  end

  describe "GET /people/new" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a successful response" do
        get new_person_url
        expect(response).to be_successful
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        get new_person_url
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "GET /people/:id/edit" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a successful response" do
        person = FactoryBot.create(:person)
        get edit_person_url(person)
        expect(response).to be_successful
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        person = FactoryBot.create(:person)
        get edit_person_url(person)
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "POST /people" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      context "with valid parameters" do
        it "creates a new Person" do
          post people_url, params: {person: valid_attributes}
          person = Person.last
          expect(person.alias).to eq "Alias"
          expect(person.biography).to eq "Amazing bio"
          expect(person.dob).to eq Date.new(2025, 1, 1)
          expect(person.dod).to eq Date.new(2026, 1, 1)
          expect(person.gender).to eq "male"
          expect(person.imdb_id).to eq "nm0000000"
          expect(person.known_for).to eq "acting"
          expect(person.original_name).to eq "OG name"
          expect(person.translated_name).to eq "Translated name"
        end

        it "redirects to the created person's edit page" do
          post people_url, params: {person: valid_attributes}
          expect(response).to redirect_to(edit_person_url(Person.last))
        end
      end

      context "with invalid parameters" do
        it "does not create a new Person" do
          expect {
            post people_url, params: {person: invalid_attributes}
          }.to change(Person, :count).by(0)
        end

        it "renders a response with 422 status (i.e. to display the 'new' template)" do
          post people_url, params: {person: invalid_attributes}
          expect(response).to have_http_status(:unprocessable_content)
        end
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        post people_url, params: {person: valid_attributes}
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "PATCH /people/:id" do
    let(:new_attributes) {
      {
        alias: "New Alias",
        biography: "New Amazing bio",
        dob: "01-01-2027",
        dod: "01-01-2029",
        gender: "female",
        imdb_id: "nm0000001",
        known_for: "writing",
        original_name: "New OG name",
        translated_name: "New Translated name"
      }
    }

    context "when user is signed in" do
      let(:user) { FactoryBot.create(:user) }

      before do
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      context "with valid parameters" do
        it "records the signed-in contributor and the biography change" do
          person = Person.create!(valid_attributes)
          original = person.biography
          updated = new_attributes.fetch(:biography)

          expect {
            patch person_url(person), params: {person: {biography: updated}}
          }.to change { person.versions.count }.by(1)

          expect(response).to have_http_status(:redirect)
          version = person.versions.find_by!(event: "update")
          expect(version).to have_attributes(whodunnit: user.id.to_s,
            catalog_record_type: "Person", catalog_record_id: person.id)
          expect(version.changeset).to eq("biography" => [original, updated])
        end

        it "updates the requested person" do
          person = Person.create! valid_attributes
          patch person_url(person), params: {person: new_attributes}
          person.reload
          expect(person.alias).to eq "New Alias"
          expect(person.biography).to eq "New Amazing bio"
          expect(person.dob).to eq Date.new(2027, 1, 1)
          expect(person.dod).to eq Date.new(2029, 1, 1)
          expect(person.gender).to eq "female"
          expect(person.imdb_id).to eq "nm0000001"
          expect(person.known_for).to eq "writing"
          expect(person.original_name).to eq "New OG name"
          expect(person.translated_name).to eq "New Translated name"
        end

        it "redirects to the person" do
          person = Person.create! valid_attributes
          patch person_url(person), params: {person: new_attributes}
          person.reload
          expect(response).to redirect_to(person_url(person))
        end
      end

      context "with invalid parameters" do
        it "renders a response with 422 status (i.e. to display the 'edit' template)" do
          person = Person.create! valid_attributes
          patch person_url(person), params: {person: invalid_attributes}
          expect(response).to have_http_status(:unprocessable_content)
        end
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        person = FactoryBot.create(:person)
        patch person_url(person), params: {person: new_attributes}
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "GET /people/:id/images" do
    context "when the user is signed in" do
      before do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a successful response" do
        person = FactoryBot.create(:person)
        get images_person_url(person)
        expect(response).to be_successful
      end
    end

    context "when the user is not signed in" do
      it "redirects to the sign in page" do
        person = FactoryBot.create(:person)
        get images_person_url(person)
        expect(response).to redirect_to new_session_path
      end
    end
  end

  it_behaves_like "public catalog changes", :person do
    let(:changes_path) { changes_person_path(record) }
  end
end
