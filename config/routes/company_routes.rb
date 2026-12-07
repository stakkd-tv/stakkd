resources :companies, except: [:destroy] do
  get :logos, on: :member
  resources :galleries, only: [] do
    get :logos, on: :collection
  end

  get :changes, on: :member
  get :load_more_changes, on: :member, path: "load-more-changes"
end
