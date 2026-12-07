resources :people, except: [:destroy] do
  get :images, on: :member
  resources :galleries, only: [] do
    get :images, on: :collection
  end

  get :changes, on: :member
  get :load_more_changes, on: :member, path: "load-more-changes"
end
