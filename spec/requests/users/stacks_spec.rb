require "rails_helper"

RSpec.describe "Users::Stacks", type: :request do
  let(:valid_attributes) {
    {
      name: "Test Stack",
      description: "This is a description",
      private: true,
      sorting_method: "position",
      sorting_direction: "desc"
    }
  }

  let(:invalid_attributes) {
    valid_attributes.merge({
      name: nil,
      sorting_method: nil,
      sorting_direction: nil
    })
  }

  describe "GET /users/:username/stacks" do
    context "when the user is private" do
      it "redirects to the user page" do
        user = FactoryBot.create(:user, private: true)
        get user_stacks_path(user)
        expect(response).to redirect_to(user_path(user))
      end
    end

    context "when the user is private but is the current user" do
      it "renders a success" do
        user = FactoryBot.create(:user, private: true)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)

        get user_stacks_path(user)
        expect(response).to have_http_status(:success)
      end
    end

    context "when the user is not private" do
      it "renders a success" do
        user = FactoryBot.create(:user, private: false)
        get user_stacks_path(user)
        expect(response).to have_http_status(:success)
      end

      it "calls for stacks with previews" do
        user = FactoryBot.create(:user, private: false)
        with_previews = instance_double(Stacks::WithPreviews)
        expect(Stacks::WithPreviews).to receive(:new).and_return(with_previews)
        expect(with_previews).to receive(:fetch).with(page: "2").and_return([{}, nil])
        get user_stacks_path(user, page: 2)
      end

      it "renders HTML when requested with Turbo Accept headers without page param" do
        user = FactoryBot.create(:user, private: false)
        get user_stacks_path(user), headers: {"Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml"}
        expect(response).to have_http_status(:success)
        expect(response.content_type).to include("text/html")
      end

      it "renders turbo_stream when requested with page param and turbo_stream Accept header" do
        user = FactoryBot.create(:user, private: false)
        get user_stacks_path(user, page: 2), headers: {"Accept" => "text/vnd.turbo-stream.html"}
        expect(response).to have_http_status(:success)
        expect(response.content_type).to include("text/vnd.turbo-stream.html")
      end
    end
  end

  describe "GET /users/:username/stacks/:id" do
    let(:stack) { FactoryBot.create(:stack, user:, private: stack_private, sorting_method: "added_at", sorting_direction: "asc") }
    let(:user) { FactoryBot.create(:user, private: user_private) }
    let(:current_user) { nil }

    let(:sort) { nil }
    let(:direction) { nil }
    let(:filters) { nil }

    before do
      if current_user
        session = Session.new(user: current_user)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(current_user)
      end
    end

    def perform
      get user_stack_path(stack, user_id: user, sort:, direction:, filters:)
    end

    shared_examples_for "user stack show page" do
      it "renders a successful response" do
        perform
        expect(response).to be_successful
      end

      context "when the stack is not a standard stack" do
        let(:stack) { user.watchlist }

        it "renders a 404" do
          perform
          expect(response).to be_not_found
        end
      end

      context "when there are filters" do
        context "with invalid filter" do
          let(:filters) { ["invalid"] }

          it "does not try to filter with the invalid value" do
            stack_items = instance_double("Association", count: 0)
            allow_any_instance_of(Stack).to receive(:stack_items).and_return(stack_items)
            allow(stack_items).to receive(:where).with(item_type: []).and_return(stack_items)
            ordered = instance_double("Association")
            expect(stack_items).to receive(:ordered_by_added_at).and_return(ordered)
            expect(ordered).to receive(:includes).and_return([])
            perform
          end
        end

        context "with valid filter" do
          let(:filters) { ["Movie"] }

          it "filters by the media type" do
            stack_items = instance_double("Association", count: 0)
            allow_any_instance_of(Stack).to receive(:stack_items).and_return(stack_items)
            allow(stack_items).to receive(:where).with(item_type: ["Movie"]).and_return(stack_items)
            ordered = instance_double("Association")
            expect(stack_items).to receive(:ordered_by_added_at).and_return(ordered)
            expect(ordered).to receive(:includes).and_return([])
            perform
          end
        end
      end

      context "when there is a sort param" do
        context "when the param is valid" do
          let(:sort) { "position" }

          it "sets the sort to the param" do
            stack_items = instance_double("Association", count: 0)
            allow_any_instance_of(Stack).to receive(:stack_items).and_return(stack_items)
            allow(stack_items).to receive(:where).and_return(stack_items)
            ordered = instance_double("Association")
            expect(stack_items).to receive(:ordered_by_position).and_return(ordered)
            expect(ordered).to receive(:includes).and_return([])
            perform
            assert_select "select#sort" do
              assert_select "option[selected][value='position']"
            end
          end
        end

        context "when the param is not valid" do
          let(:sort) { "invalid" }

          it "sets the sort to the default" do
            stack_items = instance_double("Association", count: 0)
            allow_any_instance_of(Stack).to receive(:stack_items).and_return(stack_items)
            allow(stack_items).to receive(:where).and_return(stack_items)
            ordered = instance_double("Association")
            expect(stack_items).to receive(:ordered_by_added_at).and_return(ordered)
            expect(ordered).to receive(:includes).and_return([])
            perform
            assert_select "select#sort" do
              assert_select "option[selected][value='added_at']"
            end
          end
        end
      end

      context "when there is a direction param" do
        context "when the param is valid" do
          let(:direction) { "desc" }

          it "sets the sort to the param" do
            stack_items = instance_double("Association", count: 0)
            allow_any_instance_of(Stack).to receive(:stack_items).and_return(stack_items)
            allow(stack_items).to receive(:where).and_return(stack_items)
            ordered = instance_double("Association")
            expect(stack_items).to receive(:ordered_by_added_at).with(:desc).and_return(ordered)
            expect(ordered).to receive(:includes).and_return([])
            perform
            assert_select "i[data-direction='desc']"
          end
        end

        context "when the param is not valid" do
          let(:direction) { "invalid" }

          it "sets the sort to the default" do
            stack_items = instance_double("Association", count: 0)
            allow_any_instance_of(Stack).to receive(:stack_items).and_return(stack_items)
            allow(stack_items).to receive(:where).and_return(stack_items)
            ordered = instance_double("Association")
            expect(stack_items).to receive(:ordered_by_added_at).with(:asc).and_return(ordered)
            expect(ordered).to receive(:includes).and_return([])
            perform
            assert_select "i[data-direction='asc']"
          end
        end
      end
    end

    context "when the stack is public" do
      let(:current_user) { nil }
      let(:stack_private) { false }
      let(:user_private) { false }

      it_behaves_like "user stack show page"
    end

    context "when the stack is private" do
      let(:current_user) { nil }
      let(:stack_private) { true }
      let(:user_private) { false }

      it "redirects to the user page with a flash message" do
        perform
        expect(response).to redirect_to(user_path(user))
        expect(flash[:notice]).to eq("This stack is private.")
      end

      it "shows the redirect notice on the profile page" do
        get user_stack_path(stack, user_id: user)
        expect(response).to redirect_to(user_path(user))

        follow_redirect!
        assert_select "[data-controller='flash-item']", text: "This stack is private.", count: 1
      end
    end

    context "when the stack is not marked as private but the user is" do
      let(:current_user) { nil }
      let(:stack_private) { false }
      let(:user_private) { true }

      it "redirects to the user page" do
        perform
        expect(response).to redirect_to(user_path(user))
      end
    end

    context "when the stack is private but is created by the current user" do
      let(:current_user) { user }
      let(:stack_private) { true }
      let(:user_private) { false }

      it_behaves_like "user stack show page"
    end

    context "when the stack is created by the current user, who is private" do
      let(:current_user) { user }
      let(:stack_private) { false }
      let(:user_private) { true }

      it_behaves_like "user stack show page"
    end
  end

  describe "GET /users/:username/stacks/new" do
    let(:user) { FactoryBot.create(:user, :confirmed) }

    context "when current user is not the same as the user being viewed" do
      it "redirects" do
        user = FactoryBot.create(:user)
        get new_user_stack_path(user)
        expect(response).to redirect_to(user_path(user))
      end
    end

    context "when the user is the same as the user being viewed" do
      it "renders a successful response" do
        user = FactoryBot.create(:user)
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)

        get new_user_stack_path(user)
        expect(response).to have_http_status(:success)
      end
    end
  end

  describe "POST /users/:username/stacks" do
    context "when the user is the same as the user for the stack" do
      before do
        @user = FactoryBot.create(:user)
        session = Session.new(user: @user)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(@user)
      end

      context "with valid parameters" do
        it "creates a new Stack" do
          post user_stacks_path(@user), params: {stack: valid_attributes}
          stack = Stack.includes(:user).last
          expect(stack.user).to eq @user
          expect(stack.name).to eq "Test Stack"
          expect(stack.description).to eq "This is a description"
          expect(stack.type).to eq "standard"
          expect(stack.sorting_method).to eq "position"
          expect(stack.sorting_direction).to eq "desc"
          expect(stack.private).to eq true
        end

        it "redirects to the stacks page" do
          post user_stacks_path(@user), params: {stack: valid_attributes}
          expect(response).to redirect_to(user_stacks_path(@user))
        end
      end

      context "with invalid parameters" do
        it "does not create a new stack" do
          expect {
            post user_stacks_path(@user), params: {stack: invalid_attributes}
          }.to change(Stack, :count).by(0)
        end

        it "renders a response with 422 status (i.e. to display the 'new' template)" do
          post user_stacks_path(@user), params: {stack: invalid_attributes}
          expect(response).to have_http_status(:unprocessable_content)
        end
      end
    end

    context "when the user is not the same as the user for this stack" do
      it "redirects" do
        user = FactoryBot.create(:user)
        post user_stacks_path(user), params: {stack: valid_attributes}
        expect(response).to redirect_to user_path(user)
      end
    end
  end

  describe "PATCH /users/:username/stacks/:id" do
    let(:user) { FactoryBot.create(:user, :confirmed) }
    let(:stack) { FactoryBot.create(:stack, user:, name: "Amazing Stack") }

    def perform
      patch user_stack_path(stack, user_id: user), params: {stack: params}
    end

    context "when the user is not the current logged in user" do
      let(:params) { valid_attributes }

      before do
        another_user = FactoryBot.create(:user)
        session = Session.new(user: another_user)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(another_user)
      end

      it "redirects to the user page" do
        perform
        expect(response).to redirect_to user_path(user)
      end

      it "does not update the stack" do
        perform
        expect(stack.reload.name).to eq("Amazing Stack")
      end
    end

    context "when the stack does not belong to the current user" do
      let(:stack) { FactoryBot.create(:stack, name: "Amazing Stack") }
      let(:params) { valid_attributes }

      before do
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a 404" do
        perform
        expect(response).to have_http_status(:not_found)
      end

      it "does not update the stack" do
        perform
        expect(stack.reload.name).to eq("Amazing Stack")
      end
    end

    context "when the stack belongs to the current user" do
      before do
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      context "with valid params" do
        let(:params) { valid_attributes }

        it "updates the stack" do
          perform
          stack.reload
          expect(stack.name).to eq("Test Stack")
          expect(stack.description).to eq("This is a description")
          expect(stack.private).to be(true)
          expect(stack.sorting_method).to eq("position")
          expect(stack.sorting_direction).to eq("desc")
        end

        it "renders json" do
          perform
          expect(response).to have_http_status(:ok)
          json = JSON.parse(response.body)
          expect(json).to eq({
            "name" => "Test Stack",
            "description" => "This is a description",
            "private" => true,
            "sorting_method" => "position",
            "sorting_direction" => "desc"
          })
        end
      end

      context "with invalid params" do
        let(:params) { invalid_attributes }

        it "does not update the stack" do
          perform
          expect(stack.reload.name).to eq("Amazing Stack")
        end

        it "renders errors in json" do
          perform
          expect(response).to have_http_status(:unprocessable_content)
          json = JSON.parse(response.body)
          expect(json["errors"]).to contain_exactly(
            {"name" => ["Name can't be blank"]},
            {"sorting_method" => ["Sorting method is not included in the list"]},
            {"sorting_direction" => ["Sorting direction is not included in the list"]}
          )
        end
      end
    end
  end

  describe "DELETE /users/:username/stacks/:id" do
    let(:user) { FactoryBot.create(:user, :confirmed) }
    let(:stack) { FactoryBot.create(:stack, user:) }

    def perform(format: :html)
      delete user_stack_path(user, stack, format:)
    end

    context "when the user is not the current logged in user" do
      before do
        another_user = FactoryBot.create(:user)
        session = Session.new(user: another_user)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(another_user)
      end

      it "redirects to the user page" do
        perform
        expect(response).to redirect_to user_path(user)
      end

      it "does not delete the stack" do
        perform
        expect(Stack.standard.count).to eq(1)
      end
    end

    context "when the stack does not belong to the current user" do
      let(:stack) { FactoryBot.create(:stack) }

      before do
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      it "renders a 404" do
        perform
        expect(response).to have_http_status(:not_found)
      end

      it "does not delete the stack" do
        perform
        expect(Stack.standard.count).to eq(1)
      end
    end

    context "when the stack belongs to the current user" do
      before do
        session = Session.new(user:)
        allow(Current).to receive(:session).and_return(session)
        allow(Current).to receive(:user).and_return(user)
      end

      context "when the request is HTML" do
        it "deletes the stack" do
          perform
          expect(Stack.standard.count).to eq(0)
        end

        it "redirects to the user stacks page" do
          perform
          expect(response).to redirect_to user_stacks_path(user)
        end
      end

      context "when the request is JSON" do
        it "deletes the stack" do
          perform(format: :json)
          expect(Stack.standard.count).to eq(0)
        end

        it "renders json" do
          perform(format: :json)
          expect(response).to have_http_status(:ok)
          json = JSON.parse(response.body)
          expect(json).to eq({"success" => true})
        end
      end
    end
  end
end
