resources :shows, except: [:destroy] do
  resources :alternative_names, only: [:index, :create, :update], path: "alternative-names"
  resources :cast_members, only: [:index, :create, :update, :destroy], path: "cast-members" do
    post :move, on: :member
  end
  resources :crew_members, only: [:index, :create, :update, :destroy], path: "crew-members"
  resources :content_ratings, only: [:index, :create, :destroy], path: "content-ratings"
  resources :genre_assignments, only: [:index, :create, :destroy], path: "genre-assignments"
  resources :keywords, only: [:index, :create, :destroy]
  resources :company_assignments, only: [:index, :create, :destroy], path: "company-assignments"
  resources :taglines, only: [:index, :create, :update, :destroy] do
    post :move, on: :member
  end
  resources :videos, only: [:index, :create, :destroy]
  resources :galleries, only: [] do
    get :posters, on: :collection
    get :backgrounds, on: :collection
    get :logos, on: :collection
    get :videos, on: :collection
  end
  resources :seasons, except: [:index, :destroy] do
    resources :season_regulars, only: [:index, :create, :update, :destroy], path: "season-regulars" do
      post :move, on: :member
    end
    resources :videos, only: [:index, :create, :destroy]
    resources :galleries, only: [] do
      get :posters, on: :collection
      get :videos, on: :collection
    end
    resources :episodes, except: [:index, :destroy] do
      resources :guest_stars, only: [:index, :create, :update, :destroy], path: "guest-stars" do
        post :move, on: :member
      end
      resources :crew_members, only: [:index, :create, :update, :destroy], path: "crew-members"
      resources :videos, only: [:index, :create, :destroy]

      get :backgrounds, on: :member
      get :cast, on: :member
      get :load_more_top_stacks, on: :member, path: "load-more-top-stacks"
      get :changes, on: :member
      get :load_more_changes, on: :member, path: "load-more-changes"

      put :set_rating, on: :member, path: "rating"
      delete :remove_rating, on: :member, path: "rating"

      get :collection, on: :member
      post :add_to_collection, on: :member
      delete :remove_collection_formats, on: :member
      delete :remove_from_collection, on: :member

      post :add_to_history, on: :member
      post :add_to_stack, on: :member
      post :create_and_add_to_stack, on: :member
      post :add_to_watchlist, on: :member

      delete :remove_from_history, on: :member
      delete :remove_from_stack, on: :member
      delete :remove_from_watchlist, on: :member
    end

    get :posters, on: :member
    get :cast, on: :member
    get :load_more_top_stacks, on: :member, path: "load-more-top-stacks"
    get :changes, on: :member
    get :load_more_changes, on: :member, path: "load-more-changes"

    put :set_rating, on: :member, path: "rating"
    delete :remove_rating, on: :member, path: "rating"

    get :collection, on: :member
    post :add_to_collection, on: :member
    delete :remove_collection_formats, on: :member
    delete :remove_from_collection, on: :member

    post :add_to_history, on: :member
    post :add_to_stack, on: :member
    post :create_and_add_to_stack, on: :member
    post :add_to_watchlist, on: :member

    delete :remove_from_history, on: :member
    delete :remove_from_stack, on: :member
    delete :remove_from_watchlist, on: :member
  end

  get :posters, on: :member
  get :poster, on: :member
  get :backgrounds, on: :member
  get :logos, on: :member
  get :cast, on: :member
  get :load_more_top_stacks, on: :member, path: "load-more-top-stacks"
  get :changes, on: :member
  get :load_more_changes, on: :member, path: "load-more-changes"

  put :set_rating, on: :member, path: "rating"
  delete :remove_rating, on: :member, path: "rating"

  get :collection, on: :member
  post :add_to_collection, on: :member
  delete :remove_collection_formats, on: :member
  delete :remove_from_collection, on: :member

  post :add_to_history, on: :member
  post :add_to_stack, on: :member
  post :create_and_add_to_stack, on: :member
  post :add_to_watchlist, on: :member

  delete :remove_from_history, on: :member
  delete :remove_from_stack, on: :member
  delete :remove_from_watchlist, on: :member
end
