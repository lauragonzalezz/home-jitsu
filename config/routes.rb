Rails.application.routes.draw do
  devise_for :users, controllers: {
    sessions: "users/sessions",
    registrations: "users/registrations"
  }
  resources :users do
    resources :reviews
  end

  resources :events do
    get "invite_partners", to: "partners#invite_partners_list"
  end

  resources :guests, only: %i[create destroy]

  resources :partners, only: %i[index create destroy]

  resources :chatrooms, only: %i[show create] do
    resources :messages, only: :create
    patch :read, on: :member
  end

  root to: "pages#home"

  get "my_messages", to: "chatrooms#my_messages"

  get "my_events", to: "events#my_events"

  get "my_invites", to: "events#my_invites"

  get "notifications", to: "notifications#index"

  patch "/partners/:id/accept", to: "partners#accept", as: :accept
  patch "/partners/:id/reject", to: "partners#reject", as: :reject

  patch "/guests/:id/accept", to: "guests#accept", as: :accept_guest
  patch "/guests/:id/reject", to: "guests#reject", as: :reject_guest

  post "/guests/invite_link", to: "guests#invite", as: :invite
end
