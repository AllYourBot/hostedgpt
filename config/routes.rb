Rails.application.routes.draw do
  root to: "assistants#index"

  resources :users, only: [:new, :create, :update]

  resources :assistants do
    resources :messages, only: [:new, :create, :edit]
    post :reorder, on: :collection
  end

  resources :conversations, only: [:index, :show, :edit, :update, :destroy] do
    resources :messages, only: [:index]
    resource :pin, only: [:create, :destroy]
    resource :share_link, only: :destroy
    post :reorder, on: :collection
    member do
      post :bookmark
      post :unbookmark
      post :react
      post :unreact
    end
  end

  get "/bookmarks", to: "conversations#bookmarked_page", as: :bookmarked_page
  resources :scheduled_prompts, path: "scheduled", except: [:show] do
    post :run, on: :member
  end

  get "share/:share_token", to: "conversations#public_show", as: :public_conversation

  resources :messages, only: [:show, :update] do
    member do
      post :bookmark
      post :unbookmark
    end
  end

  resource :speech, only: :create

  namespace :settings do
    resources :assistants, except: [:show] do
      resources :documents, only: [:create, :destroy]
    end
    resource :person, only: [:edit, :update]
    resources :language_models do
      get :test, to: "language_models#test"
    end
    resources :api_services, except: [:show]  do
      post :test, to: "api_services#test"
    end
    resources :memories, only: [:index, :create, :destroy] do
      delete :destroy, to: "memories#destroy_all", on: :collection
    end
    resources :connectors, except: [:show]
    resources :google_app_credentials, only: :destroy
  end

  namespace :admin do
    resources :users, except: :show
    resources :api_services, except: :show do
      post :sync_models, on: :collection
    end
    resources :features, only: [:index, :update], param: :name
  end

  get "/login", to: "authentications#new"
  post "/login", to: "authentications#create"
  get "/register", to: "users#new"
  get "/logout", to: "authentications#destroy"

  if Feature.password_reset_email?
    resources :password_resets, only: [:new, :create]
    resource :password_credential, only: [:edit, :update]
  end

  get "/auth/microsoft_graph/callback" => "authentications/microsoft_graph_oauth#create", as: :microsoft_graph_oauth, provider: "microsoft_graph"
  get "/auth/:provider/callback" => "authentications/google_oauth#create", as: :google_oauth
  get "/auth/failure" => "authentications/google_oauth#failure" # connected in omniauth.rb

  # resources :documents  TODO: finish this feature

  get "/rails/active_storage/postgresql/:encoded_key/*filename" => "active_storage/postgresql#show", as: :rails_postgresql_service
  put "/rails/active_storage/postgresql/:encoded_token" => "active_storage/postgresql#update", as: :update_rails_postgresql_service

  get "up" => "rails/health#show", as: :rails_health_check
end
