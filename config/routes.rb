Rails.application.routes.draw do
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", :as => :rails_health_check

  # Defines the root path route ("/")
  root "pages#index"

  resource :session
  resources :passwords, param: :token

  draw :admin
  draw :movie_routes
  draw :show_routes
  draw :franchise_routes
  draw :people_routes
  draw :company_routes

  resources :comments, only: [:index, :new, :create, :edit, :update, :destroy] do
    get :reply, on: :member, action: :new_reply
    get :replies, on: :member
    post :replies, on: :member, action: :create
  end

  scope "reactions/:target_type/:target_id", constraints: {target_type: Regexp.union(Reaction::TARGETS.keys), target_id: /[1-9][0-9]*/} do
    get "/", to: "reactions#show", as: :reaction
    put "/", to: "reactions#update"
    delete "/", to: "reactions#destroy"
  end

  resources :users, only: [:show, :new, :create, :update] do
    resources :stacks, except: [:edit], controller: "users/stacks" do
      resources :stack_items, only: [:destroy], controller: "users/stack_items" do
        patch :move, on: :member
      end
    end
    resources :history, only: [:index], controller: "users/history"
    resources :history_items, only: [:destroy], controller: "users/history_items"
    resources :ratings, only: [:index], controller: "users/ratings"
    resources :comments, only: [:index], controller: "users/comments"

    get "collection", to: "users/collections#index", as: :collection
    get "collection/shows/:show_id", to: "users/collections#show", as: :collection_show
    get "collection/shows/:show_id/seasons/:season_number", to: "users/collections#season", as: :collection_season

    get :watchlist, on: :member

    get :confirm, on: :collection
  end
  get "settings", to: "users#settings", as: :user_settings
  resources :confirmation_tokens, only: [:new, :create], path: "confirmations"
  resources :notifications, only: :index

  resources :official_stacks, only: [:show], path: "stacks/official"

  resources :genres, only: [:index]
  resources :countries, only: [:index]
  resources :languages, only: [:index]

  resources :search, only: [:index, :show]

  get "about" => "pages#about", :as => :about
  get "stacks" => "pages#stacks", :as => :stacks
  get "contribute" => "pages#contribute", :as => :contribute

  post "uploads" => "images#upload", :as => :upload
end
