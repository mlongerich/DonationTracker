Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Authentication routes (OmniAuth)
  get "/auth/google_oauth2/callback", to: "auth#google_oauth2"
  # Dev login issues an admin token with no password. Never route it outside development and test.
  get "/auth/dev_login", to: "auth#dev_login" if Rails.env.development? || Rails.env.test?
  delete "/auth/logout", to: "auth#logout"
  get "/auth/me", to: "auth#me"

  # API routes
  namespace :api do
    # Health check endpoint for E2E test infrastructure
    get "health", to: "health#index"

    resources :donors, only: [ :create, :show, :index, :update, :destroy ] do
      post "merge", action: :merge, on: :collection
      get "export", action: :export, on: :collection
      post "restore", action: :restore, on: :member
    end

    resources :donations, only: [ :index, :create, :show ]

    resources :projects, only: [ :index, :show, :create, :update, :destroy ] do
      post "archive", action: :archive, on: :member
      post "restore", action: :restore, on: :member
    end

    resources :children, only: [ :index, :show, :create, :update, :destroy ] do
      post "archive", action: :archive, on: :member
      post "restore", action: :restore, on: :member
      resources :sponsorships, only: [ :index ]
    end

    resources :sponsorships, only: [ :index, :create, :update, :destroy ] do
      member do
        put :end
        patch :reactivate
      end
    end

    # Search endpoint
    get "search/project_or_child", to: "search#project_or_child"

    # Admin endpoints
    post "admin/import/stripe_payments", to: "admin#import_stripe_payments"
    get "admin/stripe_pending_charges", to: "admin#stripe_pending_charges"
    resources :stripe_review_flags, only: [ :index, :destroy ]

    # Reports endpoints
    get "reports/donations", to: "reports#donations"
  end

  # Stripe donation sync
  # Webhook sits under /api so nginx's /api location reaches it (no sign-in token).
  post "/api/webhooks/stripe", to: "webhooks/stripe#create"
  # Called by the server's scheduler on 127.0.0.1:3001. nginx does not proxy /internal.
  post "/internal/stripe/sync", to: "internal/stripe_sync#create"

  # Defines the root path route ("/")
  # root "posts#index"
end
